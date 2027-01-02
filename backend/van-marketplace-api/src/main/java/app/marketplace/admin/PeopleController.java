package app.marketplace.admin;

import app.marketplace.bookings.PassengerBookings;
import app.marketplace.carsharing.CarBookingDesk;
import app.marketplace.common.audit.AuditRecorder;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.security.CurrentUser;
import app.marketplace.locations.Places;
import app.marketplace.users.People;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.media.Schema;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.Comparator;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Stream;
import org.springframework.http.HttpStatus;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/** Finds a passenger by the whole mobile or identity card number. There is no list of passengers, and every search is in the audit log. */
@RestController
@RequestMapping("/api/v1/admin/people")
@Tag(name = "Booking management, admin")
class PeopleController {

    @Schema(name = "PersonSearchBy")
    enum By { PHONE, NIC }

    @Schema(name = "PersonSearch", description = "Sent in the body, so that the number is in no address and no log")
    record Search(@NotNull By by, @NotBlank @Size(max = 30) String number) {}

    @Schema(name = "FoundPerson")
    record Person(
            @NotNull UUID id, String fullName, String phone, @Schema(description = "The last characters of the identity card number") String nicEnding,
            @NotNull Instant since) {}

    @Schema(name = "BookingService", enumAsRef = true)
    enum Service { VAN, CAR_SHARING }

    @Schema(name = "PersonBooking")
    record Booking(
            @NotNull Service service, @NotNull String reference, @NotNull Places.Name from, @NotNull Places.Name to, @NotNull Instant departsAt, @NotNull Integer people,
            @NotNull Boolean wholeVan, @NotNull BigDecimal fare, @Schema(description = "The passenger pays the driver") @NotNull Boolean cash, @NotNull String status,
            @Schema(description = "The ticket waits for another date") @NotNull Boolean held, @Schema(description = "The booking that took its place") String replacedBy,
            @Schema(description = "Not over yet") @NotNull Boolean current) {}

    @Schema(name = "PersonBookings")
    record Bookings(@NotNull Person person, @NotNull List<Booking> bookings) {}

    private final People people;
    private final PassengerBookings vans;
    private final CarBookingDesk cars;
    private final AuditRecorder audit;

    PeopleController(People people, PassengerBookings vans, CarBookingDesk cars, AuditRecorder audit) {
        this.people = people;
        this.vans = vans;
        this.cars = cars;
        this.audit = audit;
    }

    @PostMapping("/search")
    @Operation(operationId = "findPeople", summary = "Find a passenger by the mobile or identity card number. Each search is written to the audit log")
    @Transactional
    public List<Person> find(@Valid @RequestBody Search search) {
        var found = search.by() == By.PHONE ? people.byPhone(search.number()) : people.byNic(search.number());
        if (found.isEmpty()) {
            record(null, search.by(), 0);
        }
        found.forEach(person -> record(person.id(), search.by(), found.size()));
        return found.stream().map(PeopleController::view).toList();
    }

    @GetMapping("/{id}/bookings")
    @Operation(operationId = "listBookingsOfPerson", summary = "All bookings of a passenger, the newest first. Looking is written to the audit log")
    @Transactional
    public Bookings bookings(@PathVariable UUID id) {
        var person = people.find(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "PERSON_NOT_FOUND", "There is no such person."));
        audit.record(new AuditRecorder.Entry(CurrentUser.id(), "ADMIN", "BOOKINGS_SEEN", "USER", id, null, Map.of()));
        var now = Instant.now();
        var inVans = vans.of(id).stream().map(line -> new Booking(
                Service.VAN, line.reference(), line.from(), line.to(), line.departsAt(), line.people(), line.wholeVan(), line.fare(), line.cash(), line.status(), line.held(),
                line.replacedBy(), line.held() || line.status().equals("PENDING_PAYMENT") || line.status().equals("CONFIRMED") && line.arrivesAt().isAfter(now)));
        var inCars = cars.ofPassenger(id).stream().map(one -> new Booking(
                Service.CAR_SHARING, one.reference(), one.from(), one.to(), one.departsAt(), one.seats().size(), false, one.total(), false, one.status(), false, null,
                one.status().equals("PENDING_PAYMENT") || one.status().equals("CONFIRMED")));
        return new Bookings(view(person), Stream.concat(inVans, inCars).sorted(Comparator.comparing(Booking::departsAt).reversed()).toList());
    }

    private void record(UUID person, By by, int found) {
        audit.record(new AuditRecorder.Entry(CurrentUser.id(), "ADMIN", "PERSON_SEARCHED", "USER", person, null, Map.of("by", by.name(), "found", found)));
    }

    private static Person view(People.Person person) {
        return new Person(person.id(), person.fullName(), person.phone(), person.nicEnding(), person.createdAt());
    }
}
