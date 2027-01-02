package app.marketplace.vehicles;

import app.marketplace.common.Checks;
import app.marketplace.common.Checks.Waiting;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.files.DocumentView;
import app.marketplace.common.files.Documents;
import app.marketplace.common.security.CurrentUser;
import app.marketplace.owners.Owners;
import app.marketplace.vehiclecatalog.Catalogue;
import app.marketplace.vehicles.VehicleDto.PhotoView;
import app.marketplace.vehicles.VehicleDto.View;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.util.Collection;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** What a check may see and change. The check itself, with its history, is in the module vehicleverification. */
@Service
@Transactional
public class VehicleReview {

    private static final String WAITS = """
            (v.verification_status = 'PENDING' OR (v.verification_status = 'VERIFIED' AND v.operating_status <> 'RETIRED'
              AND EXISTS (SELECT 1 FROM vehicle_documents p WHERE p.vehicle_id = v.id AND p.status = 'PENDING')))
            """;

    private static final String ITEMS = """
            SELECT * FROM (SELECT v.id, v.variant_id, v.owner_id, v.registration_number, v.declared_passenger_seats::int AS declared_seats,
                v.verified_passenger_seats::int AS verified_seats, v.verification_status, v.operating_status, %s AS waits, v.submitted_at,
                '' AS title, '' AS company FROM vehicles v WHERE %%s) x
            """.formatted(WAITS);

    private final JdbcClient jdbc;
    private final Vehicles vehicles;
    private final Owners owners;
    private final Catalogue catalogue;

    VehicleReview(JdbcClient jdbc, Vehicles vehicles, Owners owners, Catalogue catalogue) {
        this.jdbc = jdbc;
        this.vehicles = vehicles;
        this.owners = owners;
        this.catalogue = catalogue;
    }

    @Transactional(readOnly = true)
    public Waiting waiting() {
        return jdbc.sql("SELECT count(*), min(submitted_at) FROM vehicles v WHERE " + WAITS).query((row, n) -> {
            var oldest = row.getObject(2, OffsetDateTime.class);
            return new Waiting(row.getInt(1), oldest == null ? null : oldest.toInstant());
        }).single();
    }

    public record Item(
            UUID id, UUID variantId, UUID ownerId, String registrationNumber, Integer declaredSeats, Integer verifiedSeats, String verificationStatus,
            String operatingStatus, boolean waits, OffsetDateTime submittedAt, String title, String company) {

        private Item named(String title, String company) {
            return new Item(
                    id, variantId, ownerId, registrationNumber, declaredSeats, verifiedSeats, verificationStatus, operatingStatus, waits, submittedAt,
                    title, company);
        }
    }

    /** Those that wait come first. */
    @Transactional(readOnly = true)
    public List<Item> list() {
        return items(jdbc.sql(ITEMS.formatted("v.verification_status <> 'DRAFT'") + "ORDER BY NOT waits, submitted_at LIMIT 500"));
    }

    @Transactional(readOnly = true)
    public List<Item> list(Collection<UUID> ids) {
        return ids.isEmpty() ? List.of() : items(jdbc.sql(ITEMS.formatted("v.id IN (:ids)")).param("ids", ids));
    }

    private List<Item> items(JdbcClient.StatementSpec query) {
        var items = query.query(Item.class).list();
        var models = catalogue.models(items.stream().map(Item::variantId).distinct().toList());
        var names = owners.names(items.stream().map(Item::ownerId).distinct().toList());
        return items.stream().map(item -> item.named(models.get(item.variantId).title(), names.get(item.ownerId))).toList();
    }

    /** The first day on which a paper of a vehicle ends, within a month. */
    @Transactional(readOnly = true)
    public Map<UUID, LocalDate> endingPapers() {
        return vehicles.documents().ending().stream().collect(Collectors.toMap(
                Documents.Ending::parentId, Documents.Ending::on, (one, other) -> one.isBefore(other) ? one : other));
    }

    @Transactional(readOnly = true)
    public View get(UUID id) {
        return vehicles.view(id);
    }

    /** The layout of the vehicle and those before it, newest first. */
    @Transactional(readOnly = true)
    public List<VehicleDto.LayoutVersion> layouts(UUID id) {
        return vehicles.layouts(id);
    }

    @Transactional(readOnly = true)
    public String company(View vehicle) {
        return owners.find(vehicle.companyId()).orElseThrow().displayName();
    }

    @Transactional(readOnly = true)
    public ResponseEntity<byte[]> openDocument(UUID id, UUID documentId) {
        return vehicles.documents().open(id, documentId);
    }

    @Transactional(readOnly = true)
    public ResponseEntity<byte[]> openPhoto(UUID id, PhotoView side) {
        return vehicles.photo(id, side);
    }

    /** Two admins who decide at the same moment take turns. Nobody checks their own vehicle. */
    public View lock(UUID id) {
        jdbc.sql("SELECT 1 FROM vehicles WHERE id = ? FOR UPDATE").param(id).query(Integer.class).optional();
        var vehicle = vehicles.view(id);
        owners.refuseOwnCheck(vehicle.companyId(), CurrentUser.id());
        Checks.requirePossible(!vehicle.operatingStatus().equals("RETIRED"));
        return vehicle;
    }

    /** @param documentSeats and verifiedSeats are without the driver */
    public View approve(UUID id, int documentSeats, boolean printedNumberCountsDriver, int verifiedSeats, Collection<UUID> accepted) {
        var before = vehicles.view(id);
        if (documentSeats < 1 || verifiedSeats < 1 || verifiedSeats > documentSeats) {
            throw new ApiException(
                    HttpStatus.UNPROCESSABLE_CONTENT, "SEATS_WRONG", "The confirmed seats cannot be more than the registration shows without the driver.");
        }
        accept(id, accepted);
        jdbc.sql("""
                UPDATE vehicles SET verification_status = 'VERIFIED', document_passenger_seats = ?, document_count_includes_driver = ?,
                  verified_passenger_seats = ?, category_id = ?, check_message = NULL, updated_at = now() WHERE id = ?
                """).params(documentSeats, printedNumberCountsDriver, verifiedSeats, catalogue.categoryFor(before.variantId(), verifiedSeats), id).update();
        if (before.seats().size() > verifiedSeats) {
            vehicles.saveLayout(id, SeatPlan.of(before.seatTemplate(), verifiedSeats));
        }
        return vehicles.view(id);
    }

    /** New papers of an approved vehicle. The seats were confirmed before. */
    public View approveRenewal(UUID id, Collection<UUID> accepted) {
        accept(id, accepted);
        jdbc.sql("UPDATE vehicles SET check_message = NULL, updated_at = now() WHERE id = ?").param(id).update();
        return vehicles.view(id);
    }

    private void accept(UUID id, Collection<UUID> accepted) {
        vehicles.documents().requireSeen(id, accepted);
        vehicles.documents().decide(id, List.of(), accepted);
        if (!vehicles.documents().valid(id, LocalDate.now(vehicles.zone())).containsAll(Vehicles.NEEDED)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_CONTENT, "DOCUMENTS_MISSING", "A needed paper is missing or has ended.");
        }
    }

    /** An approved vehicle stays approved with its old papers when the new ones are refused. */
    public View refuse(UUID id, boolean forGood, String message, Collection<UUID> refused) {
        var before = vehicles.view(id);
        var papers = before.renewal() && refused.isEmpty()
                ? before.documents().stream().filter(d -> d.status() == DocumentView.Status.PENDING).map(DocumentView::id).toList()
                : refused;
        vehicles.documents().decide(id, papers, List.of());
        jdbc.sql("UPDATE vehicles SET verification_status = ?, check_message = ?, updated_at = now() WHERE id = ?")
                .params(before.renewal() ? "VERIFIED" : forGood ? "REJECTED" : "MORE_INFO", message, id).update();
        return vehicles.view(id);
    }

    public View suspend(UUID id, boolean suspended, String message) {
        jdbc.sql("UPDATE vehicles SET operating_status = ?, check_message = ?, updated_at = now() WHERE id = ?")
                .params(suspended ? "SUSPENDED" : "ACTIVE", suspended ? message : null, id).update();
        return vehicles.view(id);
    }
}
