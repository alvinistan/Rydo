package app.marketplace.vehicles;

import app.marketplace.common.Checks.Status;
import app.marketplace.common.audit.AuditRecorder;
import app.marketplace.common.config.MarketplaceProperties;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.files.DocumentView;
import app.marketplace.common.files.Documents;
import app.marketplace.common.files.FileKind;
import app.marketplace.common.files.PrivateFiles;
import app.marketplace.common.security.CurrentUser;
import app.marketplace.drivers.Drivers;
import app.marketplace.owners.Owners;
import app.marketplace.vehiclecatalog.Catalogue;
import app.marketplace.vehicles.SeatPlan.Place;
import app.marketplace.vehicles.SeatPlan.Template;
import app.marketplace.vehicles.VehicleDto.DocumentType;
import app.marketplace.vehicles.VehicleDto.DriverView;
import app.marketplace.vehicles.VehicleDto.Input;
import app.marketplace.vehicles.VehicleDto.LayoutVersion;
import app.marketplace.vehicles.VehicleDto.OperatingStatus;
import app.marketplace.vehicles.VehicleDto.PhotoView;
import app.marketplace.vehicles.VehicleDto.Seat;
import app.marketplace.vehicles.VehicleDto.TemplateView;
import app.marketplace.vehicles.VehicleDto.View;
import java.time.Instant;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.time.ZoneId;
import java.util.Comparator;
import java.util.EnumSet;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import java.util.stream.IntStream;
import java.util.stream.Stream;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.multipart.MultipartFile;

/** The vehicles of a company: details, seats, papers and photos. */
@Service
@Transactional
public class Vehicles {

    static final List<String> NEEDED = List.of("REGISTRATION", "INSURANCE", "REVENUE_LICENCE");
    private static final int MAX_VEHICLES = 200;

    private final JdbcClient jdbc;
    private final Owners owners;
    private final Drivers drivers;
    private final Catalogue catalogue;
    private final PrivateFiles files;
    private final AuditRecorder audit;
    private final ApplicationEventPublisher events;
    private final ZoneId zone;
    private final Documents documents;

    Vehicles(
            JdbcClient jdbc, Owners owners, Drivers drivers, Catalogue catalogue, PrivateFiles files, AuditRecorder audit,
            ApplicationEventPublisher events, MarketplaceProperties properties) {
        this.jdbc = jdbc;
        this.owners = owners;
        this.drivers = drivers;
        this.catalogue = catalogue;
        this.files = files;
        this.audit = audit;
        this.events = events;
        this.zone = properties.timeZone();
        this.documents = new Documents(jdbc, files, zone, "vehicle_documents", "vehicle_id");
    }

    /** The few facts on which rules depend. */
    record Core(
            UUID id, UUID ownerId, UUID variantId, String registrationNumber, short manufactureYear, short declaredPassengerSeats,
            Short verifiedPassengerSeats, String verificationStatus, String operatingStatus) {

        int seatLimit() {
            return verifiedPassengerSeats == null ? declaredPassengerSeats : verifiedPassengerSeats;
        }
    }

    // ---- the company

    @Transactional(readOnly = true)
    List<View> mine() {
        return views("v.owner_id = :value AND v.operating_status <> 'RETIRED'", owners.current().id());
    }

    @Transactional(readOnly = true)
    View mine(UUID id) {
        return view(own(owners.current(), id).id());
    }

    View add(Input input) {
        var owner = owners.currentForChange();
        if (jdbc.sql("SELECT count(*) FROM vehicles WHERE owner_id = ?").param(owner.id()).query(Integer.class).single() >= MAX_VEHICLES) {
            throw new ApiException(HttpStatus.CONFLICT, "TOO_MANY_VEHICLES", "Please contact support to add more vehicles.");
        }
        UUID id;
        try {
            id = jdbc.sql("""
                    INSERT INTO vehicles (owner_id, variant_id, category_id, registration_number, body_type, roof_type, manufacture_year, fuel_type,
                      transmission, colour, air_conditioned, luggage_capacity_note, luggage_pieces, declared_passenger_seats)
                    VALUES (:owner, :variant, :category, :number, :body, :roof, :year, :fuel, :transmission, :colour, :ac, :note, :luggage, :seats)
                    RETURNING id
                    """).params(values(input)).param("owner", owner.id()).query(UUID.class).single();
        } catch (DataIntegrityViolationException e) {
            throw numberInUse();
        }
        saveFeatures(id, input.features());
        saveLayout(id, SeatPlan.of(input.seatTemplate() == null ? Template.STANDARD : input.seatTemplate(), input.passengerSeats()));
        log(id, "CREATE");
        return view(id);
    }

    View update(UUID id, Input input) {
        var vehicle = ownForChange(id);
        var status = Status.valueOf(vehicle.verificationStatus());
        var checkedFactsSame = vehicle.variantId().equals(input.variantId())
                && vehicle.registrationNumber().equals(RegistrationNumber.normal(input.registrationNumber()))
                && vehicle.manufactureYear() == input.manufactureYear() && vehicle.declaredPassengerSeats() == input.passengerSeats();
        if (status == Status.PENDING || status == Status.VERIFIED && !checkedFactsSame) {
            throw locked();
        }
        var values = values(input);
        if (status == Status.VERIFIED) {
            values.put("category", catalogue.categoryFor(input.variantId(), vehicle.seatLimit()));
        }
        try {
            jdbc.sql("""
                    UPDATE vehicles SET variant_id = :variant, category_id = :category, registration_number = :number, body_type = :body, roof_type = :roof,
                      manufacture_year = :year, fuel_type = :fuel, transmission = :transmission, colour = :colour, air_conditioned = :ac,
                      luggage_capacity_note = :note, luggage_pieces = :luggage, declared_passenger_seats = :seats, updated_at = now() WHERE id = :id
                    """).params(values).param("id", id).update();
        } catch (DataIntegrityViolationException e) {
            throw numberInUse();
        }
        saveFeatures(id, input.features());
        var places = places(id);
        var template = SeatPlan.template(places, vehicle.seatLimit());
        var wanted = input.seatTemplate() == null ? template : input.seatTemplate();
        if (vehicle.declaredPassengerSeats() != input.passengerSeats() || wanted != template && wanted != Template.CUSTOM) {
            change(id, places, SeatPlan.of(wanted, status == Status.VERIFIED ? vehicle.seatLimit() : input.passengerSeats()));
        }
        log(id, "UPDATE");
        return view(id);
    }

    private Map<String, Object> values(Input input) {
        var model = catalogue.activeModel(input.variantId());
        catalogue.checkFeatures(input.features());
        var values = new HashMap<String, Object>();
        values.put("variant", input.variantId());
        values.put("category", catalogue.categoryFor(input.variantId(), input.passengerSeats()));
        values.put("number", RegistrationNumber.normal(input.registrationNumber()));
        values.put("body", model.bodyType());
        values.put("roof", model.roofType());
        values.put("year", input.manufactureYear());
        values.put("fuel", input.fuelType());
        values.put("transmission", input.transmission());
        values.put("colour", input.colour());
        values.put("ac", input.airConditioned());
        values.put("note", input.luggageNote());
        values.put("luggage", input.luggagePieces());
        values.put("seats", input.passengerSeats());
        return values;
    }

    private void saveFeatures(UUID id, Map<UUID, String> features) {
        jdbc.sql("DELETE FROM vehicle_feature_values WHERE vehicle_id = ?").param(id).update();
        features.forEach((feature, value) -> jdbc.sql("INSERT INTO vehicle_feature_values (vehicle_id, feature_id, value) VALUES (?, ?, ?)")
                .params(id, feature, value).update());
    }

    View changeStatus(UUID id, OperatingStatus status) {
        ownForChange(id);
        jdbc.sql("UPDATE vehicles SET operating_status = ?, updated_at = now() WHERE id = ?").params(status.name(), id).update();
        log(id, status.name());
        return view(id);
    }

    /** For a sold vehicle. The record stays, and its new owner can register the number. */
    void retire(UUID id) {
        ownForChange(id);
        jdbc.sql("UPDATE vehicles SET operating_status = 'RETIRED', updated_at = now() WHERE id = ?").param(id).update();
        jdbc.sql("DELETE FROM vehicle_driver_assignments WHERE vehicle_id = ? AND lower(effective) >= now()").param(id).update();
        jdbc.sql("UPDATE vehicle_driver_assignments SET effective = tstzrange(lower(effective), now()) WHERE vehicle_id = ? AND effective @> now()")
                .param(id).update();
        log(id, "RETIRE");
    }

    View changeLayout(UUID id, List<Place> seats) {
        var vehicle = ownForChange(id);
        var places = new HashSet<List<Integer>>();
        var driver = List.of(1, SeatPlan.COLUMNS);
        for (var seat : seats) {
            var place = List.of(seat.row(), seat.column());
            if (place.equals(driver) || !places.add(place)) {
                throw invalid("LAYOUT_WRONG", "Two seats are in one place, or one is in the place of the driver.");
            }
        }
        if (seats.size() > vehicle.seatLimit()) {
            throw invalid("TOO_MANY_SEATS", "This vehicle may have " + vehicle.seatLimit() + " passenger seats at most.");
        }
        if (seats.stream().allMatch(seat -> seat.kind() == SeatPlan.Kind.CLOSED)) {
            throw invalid("NO_SEATS_OPEN", "At least one seat must be for sale.");
        }
        change(id, places(id), seats);
        return view(id);
    }

    /** What an owner can start from with this many passenger seats. */
    static List<TemplateView> templates(int seats) {
        return Stream.of(Template.STANDARD, Template.BUS, Template.NO_SEATS)
                .map(one -> new TemplateView(one, numbered(SeatPlan.of(one, seats))))
                .filter(one -> one.template() == Template.STANDARD || one.seats().stream().anyMatch(seat -> seat.kind().equals("NORMAL")) && seats > 1)
                .toList();
    }

    private void change(UUID id, List<Place> before, List<Place> after) {
        saveLayout(id, after);
        log(id, "CHANGE_LAYOUT", seatsOf(before), seatsOf(after));
    }

    private static Map<String, ?> seatsOf(List<Place> places) {
        var closed = numbered(places).stream().filter(seat -> seat.kind().equals("CLOSED")).map(Seat::label).collect(Collectors.joining(", "));
        return Map.of("seats", places.size(), "notForSale", closed);
    }

    /** Seats have their numbers from the front to the back and from left to right. */
    private static List<Seat> numbered(List<Place> places) {
        var sorted = places.stream().sorted(Comparator.comparing(Place::row).thenComparing(Place::column)).toList();
        return IntStream.range(0, sorted.size()).mapToObj(i -> new Seat(
                String.valueOf(i + 1), sorted.get(i).row(), sorted.get(i).column(), sorted.get(i).kind().name())).toList();
    }

    private List<Place> places(UUID id) {
        return places(seats(id));
    }

    private static List<Place> places(List<Seat> seats) {
        return seats.stream().map(seat -> new Place(seat.row(), seat.column(), SeatPlan.Kind.valueOf(seat.kind()))).toList();
    }

    /** The newest versions of the layout, for the admin. */
    List<LayoutVersion> layouts(UUID id) {
        record Row(UUID id, int version, OffsetDateTime createdAt, String name) {}
        int limit = core(id).orElseThrow(Vehicles::notFound).seatLimit();
        return jdbc.sql("""
                SELECT l.id, l.version, l.created_at, coalesce(u.full_name, u.email) AS name FROM vehicle_seat_layouts l LEFT JOIN users u ON u.id = l.created_by
                WHERE l.vehicle_id = ? ORDER BY l.version DESC LIMIT 20
                """).param(id).query(Row.class).list().stream().map(row -> {
                    var seats = seatsIn(row.id);
                    return new LayoutVersion(row.version, row.createdAt.toInstant(), row.name, SeatPlan.template(places(seats), limit), seats);
                }).toList();
    }

    /** Always a new version, so that a trip keeps the seats it was sold with. */
    void saveLayout(UUID id, List<Place> seats) {
        jdbc.sql("SELECT 1 FROM vehicles WHERE id = ? FOR UPDATE").param(id).query(Integer.class).single();
        jdbc.sql("UPDATE vehicle_seat_layouts SET is_current = false WHERE vehicle_id = ? AND is_current").param(id).update();
        var layout = jdbc.sql("""
                INSERT INTO vehicle_seat_layouts (vehicle_id, version, row_count, column_count, is_current, created_by)
                SELECT :id, coalesce(max(version), 0) + 1, :rows, :columns, true, :user FROM vehicle_seat_layouts WHERE vehicle_id = :id RETURNING id
                """)
                .param("id", id).param("rows", seats.stream().mapToInt(Place::row).max().orElseThrow())
                .param("columns", SeatPlan.COLUMNS).param("user", CurrentUser.id()).query(UUID.class).single();
        for (var seat : numbered(seats)) {
            jdbc.sql("INSERT INTO vehicle_seats (layout_id, label, row_no, column_no, ladies_designated, closed) VALUES (?, ?, ?, ?, ?, ?)")
                    .params(layout, seat.label(), seat.row(), seat.column(), seat.kind().equals("LADIES"), seat.kind().equals("CLOSED")).update();
        }
    }

    DocumentView addDocument(UUID id, DocumentType type, MultipartFile file, LocalDate expiresOn) {
        var vehicle = ownForChange(id);
        // Insurance and revenue licence are renewed each year. The old paper counts until the new one is approved.
        if (vehicle.verificationStatus().equals("PENDING")) {
            throw locked();
        }
        if (type.ends && expiresOn == null) {
            throw invalid("EXPIRY_NEEDED", "Enter the date on which the paper ends.");
        }
        var document = documents.add(id, type.name(), file, type.ends ? expiresOn : null, CurrentUser.id());
        if (vehicle.verificationStatus().equals("VERIFIED")) {
            jdbc.sql("UPDATE vehicles SET submitted_at = now() WHERE id = ?").param(id).update();
        }
        return document;
    }

    @Transactional(readOnly = true)
    ResponseEntity<byte[]> openDocument(UUID id, UUID documentId) {
        return documents.open(own(owners.current(), id).id(), documentId);
    }

    View savePhoto(UUID id, PhotoView side, MultipartFile file) {
        var vehicle = ownForChange(id);
        if (!Status.valueOf(vehicle.verificationStatus()).isOpen()) {
            throw locked();
        }
        jdbc.sql("""
                INSERT INTO vehicle_images (vehicle_id, storage_key, view_type, sort_order) VALUES (?, ?, ?, ?)
                ON CONFLICT (vehicle_id, view_type) DO UPDATE SET storage_key = excluded.storage_key, created_at = now()
                """).params(id, files.save("vehicle-images", FileKind.withoutCameraData(Documents.bytes(file))), side.name(), side.ordinal()).update();
        return view(id);
    }

    @Transactional(readOnly = true)
    ResponseEntity<byte[]> openPhoto(UUID id, PhotoView side) {
        return photo(own(owners.current(), id).id(), side);
    }

    ResponseEntity<byte[]> photo(UUID id, PhotoView side) {
        return Documents.answer(files.read(jdbc.sql("SELECT storage_key FROM vehicle_images WHERE vehicle_id = ? AND view_type = ?")
                .params(id, side.name()).query(String.class).optional()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "PHOTO_NOT_FOUND", "There is no such photo."))));
    }

    View submit(UUID id) {
        var vehicle = ownForChange(id);
        if (!Status.valueOf(vehicle.verificationStatus()).isOpen()) {
            throw locked();
        }
        var missing = documents.missing(id, NEEDED);
        if (!missing.isEmpty()) {
            throw invalid("DOCUMENTS_MISSING", "Still needed: " + String.join(", ", missing));
        }
        var photos = EnumSet.allOf(PhotoView.class);
        photos.removeAll(photos(id));
        if (!photos.isEmpty()) {
            throw invalid("PHOTOS_MISSING", "Photos still needed: " + photos);
        }
        jdbc.sql("UPDATE vehicles SET verification_status = 'PENDING', check_message = NULL, submitted_at = now(), updated_at = now() WHERE id = ?")
                .param(id).update();
        events.publishEvent(new VehicleSubmitted(id, vehicle.verificationStatus(), vehicle.declaredPassengerSeats()));
        log(id, "SUBMIT");
        return view(id);
    }

    // ---- shared with the other classes of this module

    ZoneId zone() {
        return zone;
    }

    Core own(Owners.Owner owner, UUID id) {
        return core(id).filter(vehicle -> vehicle.ownerId().equals(owner.id())).orElseThrow(Vehicles::notFound);
    }

    Core ownForChange(UUID id) {
        var vehicle = own(owners.currentForChange(), id);
        if (Set.of("SUSPENDED", "RETIRED").contains(vehicle.operatingStatus())) {
            throw new ApiException(HttpStatus.FORBIDDEN, "VEHICLE_SUSPENDED", "This vehicle is suspended. Please contact support.");
        }
        return vehicle;
    }

    Optional<Core> core(UUID id) {
        return jdbc.sql("""
                SELECT id, owner_id, variant_id, registration_number, manufacture_year, declared_passenger_seats, verified_passenger_seats,
                       verification_status, operating_status FROM vehicles WHERE id = ?
                """).param(id).query(Core.class).optional();
    }

    View view(UUID id) {
        return views("v.id = :value", id).stream().findFirst().orElseThrow(Vehicles::notFound);
    }

    /** @param where comes from the code, never from input */
    List<View> views(String where, Object value) {
        var rows = jdbc.sql("SELECT * FROM vehicles v WHERE " + where + " ORDER BY v.created_at").param("value", value).query((row, n) -> {
            var id = row.getObject("id", UUID.class);
            var ownerId = row.getObject("owner_id", UUID.class);
            var status = row.getString("verification_status");
            var operating = row.getString("operating_status");
            var papers = documents.of(id);
            var valid = documents.valid(id, LocalDate.now(zone));
            var submitted = row.getObject("submitted_at", OffsetDateTime.class);
            var variant = row.getObject("variant_id", UUID.class);
            var seats = seats(id);
            var limit = row.getObject("verified_passenger_seats", Integer.class);
            return new View(
                    id, ownerId, variant, "", null, "", row.getString("body_type"), row.getString("roof_type"), row.getObject("category_id", UUID.class),
                    row.getString("registration_number"), row.getInt("manufacture_year"), row.getInt("declared_passenger_seats"),
                    row.getObject("document_passenger_seats", Integer.class), row.getObject("verified_passenger_seats", Integer.class),
                    row.getBoolean("air_conditioned"), row.getString("fuel_type"), row.getString("transmission"), row.getString("colour"),
                    row.getObject("luggage_pieces", Integer.class), row.getString("luggage_capacity_note"), features(id), status, operating,
                    status.equals("VERIFIED") && papers.stream().anyMatch(d -> d.status() == DocumentView.Status.PENDING), row.getString("check_message"),
                    submitted == null ? null : submitted.toInstant(), seats,
                    SeatPlan.template(places(seats), limit == null ? row.getInt("declared_passenger_seats") : limit), papers, documents.missing(id, NEEDED), photos(id),
                    driversOf(id, ownerId), status.equals("VERIFIED") && operating.equals("ACTIVE") && valid.containsAll(NEEDED));
        }).list();
        var models = catalogue.models(rows.stream().map(View::variantId).collect(Collectors.toSet()));
        return rows.stream().map(view -> named(view, models.get(view.variantId()))).toList();
    }

    private static View named(View v, Catalogue.Model m) {
        return new View(
                v.id(), v.companyId(), v.variantId(), m.title(), m.code(), m.variant(), v.bodyType(), v.roofType(), v.categoryId(), v.registrationNumber(),
                v.manufactureYear(), v.declaredSeats(), v.documentSeats(), v.verifiedSeats(), v.airConditioned(), v.fuelType(), v.transmission(),
                v.colour(), v.luggagePieces(), v.luggageNote(), v.features(), v.verificationStatus(), v.operatingStatus(), v.renewal(), v.message(),
                v.submittedAt(), v.seats(), v.seatTemplate(), v.documents(), v.missingDocuments(), v.photos(), v.drivers(), v.canTravel());
    }

    private Map<UUID, String> features(UUID id) {
        return jdbc.sql("SELECT feature_id, value FROM vehicle_feature_values WHERE vehicle_id = ?").param(id)
                .query((row, n) -> Map.entry(row.getObject(1, UUID.class), row.getString(2))).list().stream()
                .collect(Collectors.toMap(Map.Entry::getKey, Map.Entry::getValue));
    }

    private List<Seat> seats(UUID id) {
        return jdbc.sql("SELECT id FROM vehicle_seat_layouts WHERE vehicle_id = ? AND is_current").param(id).query(UUID.class).optional().map(this::seatsIn)
                .orElse(List.of());
    }

    private List<Seat> seatsIn(UUID layout) {
        return jdbc.sql("SELECT * FROM vehicle_seats WHERE layout_id = ? ORDER BY row_no, column_no").param(layout).query((row, n) -> new Seat(
                row.getString("label"), row.getInt("row_no"), row.getInt("column_no"),
                (row.getBoolean("closed") ? SeatPlan.Kind.CLOSED : row.getBoolean("ladies_designated") ? SeatPlan.Kind.LADIES : SeatPlan.Kind.NORMAL).name()))
                .list();
    }

    private Set<PhotoView> photos(UUID id) {
        return jdbc.sql("SELECT view_type FROM vehicle_images WHERE vehicle_id = ?").param(id).query(String.class).list().stream()
                .map(PhotoView::valueOf).collect(Collectors.toCollection(() -> EnumSet.noneOf(PhotoView.class)));
    }

    private List<DriverView> driversOf(UUID id, UUID ownerId) {
        record Row(UUID id, UUID driverId, String role, Instant from, Instant until, boolean current) {}
        var rows = jdbc.sql("""
                SELECT id, driver_id, assignment_role, lower(effective) AS starts, upper(effective) AS ends, effective @> now() AS current
                FROM vehicle_driver_assignments WHERE vehicle_id = ? ORDER BY lower(effective) DESC
                """).param(id).query((row, n) -> new Row(
                        row.getObject("id", UUID.class), row.getObject("driver_id", UUID.class), row.getString("assignment_role"),
                        row.getTimestamp("starts").toInstant(), row.getTimestamp("ends") == null ? null : row.getTimestamp("ends").toInstant(),
                        row.getBoolean("current"))).list();
        if (rows.isEmpty()) {
            return List.of();
        }
        var people = drivers.ofOwner(ownerId).stream().collect(Collectors.toMap(Drivers.Driver::id, driver -> driver));
        return rows.stream().map(row -> new DriverView(
                row.id, row.driverId, people.get(row.driverId).fullName(), row.role, row.from, row.until, row.current,
                people.get(row.driverId).mayDriveOn(drivers.today()))).toList();
    }

    private void log(UUID id, String action) {
        log(id, action, null, null);
    }

    private void log(UUID id, String action, Map<String, ?> before, Map<String, ?> after) {
        audit.record(new AuditRecorder.Entry(CurrentUser.id(), "OWNER", action, "VEHICLE", id, before, after));
    }

    static ApiException notFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "VEHICLE_NOT_FOUND", "There is no such vehicle.");
    }

    private static ApiException numberInUse() {
        return new ApiException(HttpStatus.CONFLICT, "REGISTRATION_IN_USE", "This vehicle is registered already. If it is yours, please contact support.");
    }

    private static ApiException locked() {
        return new ApiException(HttpStatus.CONFLICT, "VEHICLE_LOCKED", "These details are being checked or are approved. Contact support to change them.");
    }

    private static ApiException invalid(String code, String message) {
        return new ApiException(HttpStatus.UNPROCESSABLE_CONTENT, code, message);
    }

    /** A method, because Spring puts a proxy in front of this class and its fields are empty. */
    Documents documents() {
        return documents;
    }
}
