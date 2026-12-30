package app.marketplace.carsharing;

import app.marketplace.common.audit.AuditRecorder;
import app.marketplace.carsharing.CarOwnerDto.CarCheck;
import app.marketplace.carsharing.CarOwnerDto.CarDecision;
import app.marketplace.carsharing.CarOwnerDto.CarSummary;
import app.marketplace.carsharing.CarOwnerDto.CheckStatus;
import app.marketplace.carsharing.CarOwnerDto.Decision;
import app.marketplace.carsharing.CarOwnerDto.OwnerCheck;
import app.marketplace.carsharing.CarOwnerDto.OwnerDecision;
import app.marketplace.carsharing.CarOwnerDto.OwnerSummary;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.Checks.Waiting;
import app.marketplace.common.security.CurrentUser;
import app.marketplace.drivers.DriverState;
import app.marketplace.drivers.Drivers;
import app.marketplace.owners.Owners;
import app.marketplace.vehicles.VehicleReview;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** An admin allows a person and a car to take part in Car Sharing. Only after that can the car be on a trip. */
@Service
@Transactional
public class CarOwnerChecks {

    private final Owners owners;
    private final Drivers drivers;
    private final VehicleReview vehicles;
    private final AuditRecorder audit;
    private final CheckRecords profiles;
    private final CheckRecords cars;

    CarOwnerChecks(JdbcClient jdbc, Owners owners, Drivers drivers, VehicleReview vehicles, AuditRecorder audit) {
        this.owners = owners;
        this.drivers = drivers;
        this.vehicles = vehicles;
        this.audit = audit;
        this.profiles = CheckRecords.owners(jdbc);
        this.cars = CheckRecords.cars(jdbc);
    }

    @Transactional(readOnly = true)
    public Waiting waitingOwners() {
        return profiles.waiting();
    }

    @Transactional(readOnly = true)
    public Waiting waitingCars() {
        return cars.waiting();
    }

    @Transactional(readOnly = true)
    List<OwnerSummary> owners() {
        var entries = profiles.list();
        var names = owners.names(entries.stream().map(CheckRecords.Entry::id).toList());
        return entries.stream().map(e -> new OwnerSummary(e.id(), names.get(e.id()), e.status(), e.submittedAt())).toList();
    }

    @Transactional(readOnly = true)
    List<CarSummary> cars() {
        return summaries(cars.list());
    }

    private List<CarSummary> summaries(List<CheckRecords.Entry> entries) {
        var items = vehicles.list(entries.stream().map(CheckRecords.Entry::id).toList()).stream()
                .collect(Collectors.toMap(VehicleReview.Item::id, item -> item));
        return entries.stream().map(e -> {
            var car = items.get(e.id());
            return new CarSummary(e.id(), car.title(), car.registrationNumber(), car.company(), e.status(), e.submittedAt());
        }).toList();
    }

    @Transactional(readOnly = true)
    OwnerCheck owner(UUID id) {
        var entry = profiles.find(id).orElseThrow(CarOwnerChecks::notFound);
        var owner = owners.find(id).orElseThrow();
        var driver = CarOwners.self(drivers, owner);
        var account = owners.bankAccount(id);
        return new OwnerCheck(
                id, owner.displayName(), entry.status(), entry.submittedAt(), owner.status(), driver.map(Drivers.Driver::id).orElse(null),
                driver.map(CarOwnerChecks::licenceStatus).orElse(null), account.map(Owners.BankAccount::id).orElse(null),
                account.map(Owners.BankAccount::status).orElse(null), summaries(cars.ofOwner(id)), profiles.history(id));
    }

    @Transactional(readOnly = true)
    CarCheck car(UUID id) {
        var entry = cars.find(id).orElseThrow(CarOwnerChecks::notFound);
        var car = vehicles.list(List.of(id)).getFirst();
        return new CarCheck(
                id, car.ownerId(), car.company(), profiles.find(car.ownerId()).map(CheckRecords.Entry::status).orElse(CheckStatus.DRAFT), car.title(),
                car.registrationNumber(), entry.status(), entry.submittedAt(),
                car.operatingStatus().equals("SUSPENDED") ? "SUSPENDED" : car.verificationStatus(), car.verifiedSeats(), entry.maxSharedSeats(),
                cars.history(id));
    }

    OwnerCheck decide(UUID id, OwnerDecision input) {
        var before = profiles.lock(id).orElseThrow(CarOwnerChecks::notFound);
        owners.refuseOwnCheck(id, CurrentUser.id());
        if (approves(input.decision())) {
            var check = owner(id);
            requireChecked(check.identityStatus(), check.licenceStatus(), check.bankAccountStatus());
        }
        log(input.decision(), "CAR_OWNER", id, before.status(), profiles.decide(before, input.decision(), input.message(), null));
        return owner(id);
    }

    CarCheck decide(UUID id, CarDecision input) {
        var before = cars.lock(id).orElseThrow(CarOwnerChecks::notFound);
        owners.refuseOwnCheck(before.ownerId(), CurrentUser.id());
        var approve = input.decision() == Decision.APPROVE;
        if (approves(input.decision())) {
            var check = car(id);
            requireChecked(check.vehicleStatus());
            if (approve && input.maxSharedSeats() == null) {
                throw new ApiException(HttpStatus.UNPROCESSABLE_CONTENT, "SEATS_NEEDED", "Enter how many seats may be offered.");
            }
            if (approve && input.maxSharedSeats() > check.verifiedSeats()) {
                throw new ApiException(
                        HttpStatus.UNPROCESSABLE_CONTENT, "SEATS_WRONG", "This is more than the passenger seats confirmed in the check of the car.");
            }
        }
        log(input.decision(), "SHARED_CAR", id, before.status(),
                cars.decide(before, input.decision(), input.message(), approve ? input.maxSharedSeats() : null));
        return car(id);
    }

    private static boolean approves(Decision decision) {
        return decision == Decision.APPROVE || decision == Decision.RESTORE;
    }

    /** The papers are checked first, each on its own page. */
    private static void requireChecked(String... states) {
        for (var state : states) {
            if (!"VERIFIED".equals(state)) {
                throw new ApiException(HttpStatus.CONFLICT, "PAPERS_NOT_CHECKED", "Check and approve the papers first.");
            }
        }
    }

    private static String licenceStatus(Drivers.Driver driver) {
        return driver.state() == DriverState.SUSPENDED ? "SUSPENDED" : driver.verificationStatus();
    }

    private void log(Decision decision, String what, UUID id, CheckStatus from, CheckStatus to) {
        audit.record(new AuditRecorder.Entry(
                CurrentUser.id(), "ADMIN", decision.name(), what, id, Map.of("status", from.name()), Map.of("status", to.name())));
    }

    private static ApiException notFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "NOT_FOUND", "Nothing was sent for a check here.");
    }
}
