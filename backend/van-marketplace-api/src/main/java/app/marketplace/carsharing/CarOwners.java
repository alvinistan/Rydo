package app.marketplace.carsharing;

import app.marketplace.common.audit.AuditRecorder;
import app.marketplace.carsharing.CarOwnerDto.CarView;
import app.marketplace.carsharing.CarOwnerDto.CheckStatus;
import app.marketplace.carsharing.CarOwnerDto.OwnerView;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.security.CurrentUser;
import app.marketplace.drivers.DriverState;
import app.marketplace.drivers.Drivers;
import app.marketplace.owners.Owners;
import app.marketplace.vehicles.VehicleReview;
import java.util.List;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * What people do to become car owners. The person, the driving licence, the bank account and the car with its papers
 * are registered and checked once, by the modules that own them. Here they are only offered for Car Sharing.
 */
@Service
@Transactional
class CarOwners {

    private static final Set<String> SENT = Set.of("PENDING", "VERIFIED");

    private final JdbcClient jdbc;
    private final Owners owners;
    private final Drivers drivers;
    private final VehicleReview vehicles;
    private final AuditRecorder audit;
    private final CheckRecords profiles;
    private final CheckRecords cars;

    CarOwners(JdbcClient jdbc, Owners owners, Drivers drivers, VehicleReview vehicles, AuditRecorder audit) {
        this.jdbc = jdbc;
        this.owners = owners;
        this.drivers = drivers;
        this.vehicles = vehicles;
        this.audit = audit;
        this.profiles = CheckRecords.owners(jdbc);
        this.cars = CheckRecords.cars(jdbc);
    }

    /** Also for people who have not started. */
    @Transactional(readOnly = true)
    OwnerView mine() {
        var owner = owners.ofUser(CurrentUser.id());
        var profile = owner.flatMap(o -> profiles.find(o.id()));
        return new OwnerView(
                profile.map(CheckRecords.Entry::status).orElse(CheckStatus.DRAFT), profile.map(CheckRecords.Entry::message).orElse(null),
                emergencyPhone(jdbc, CurrentUser.id()).orElse(null),
                owner.map(o -> cars.ofOwner(o.id())).orElse(List.of()).stream()
                        .map(car -> new CarView(car.id(), car.status(), car.message(), car.maxSharedSeats())).toList());
    }

    OwnerView saveEmergencyPhone(String phone) {
        var userId = CurrentUser.id();
        jdbc.sql("INSERT INTO cs_emergency_contacts (user_id, phone) VALUES (?, ?) ON CONFLICT (user_id) DO UPDATE SET phone = excluded.phone, updated_at = now()")
                .params(userId, phone).update();
        audit.record(new AuditRecorder.Entry(userId, "USER", "UPDATE", "EMERGENCY_CONTACT", userId, null, null));
        return mine();
    }

    OwnerView submit() {
        var owner = owners.currentForChange();
        var driver = self(drivers, owner);
        if (!SENT.contains(owner.status()) || driver.filter(d -> SENT.contains(d.verificationStatus())).isEmpty()
                || owners.bankAccount(owner.id()).filter(account -> SENT.contains(account.status())).isEmpty() || emergencyPhone(jdbc, owner.userId()).isEmpty()) {
            throw invalid("REGISTRATION_INCOMPLETE", "Send your details, licence, bank account and emergency contact first.");
        }
        profiles.submit(owner.id(), owner.id());
        log("CAR_OWNER", owner.id());
        return mine();
    }

    OwnerView submitCar(UUID vehicleId) {
        var owner = owners.currentForChange();
        // A car of someone else looks the same as one that does not exist.
        var car = vehicles.list(List.of(vehicleId)).stream()
                .filter(v -> v.ownerId().equals(owner.id()) && !v.operatingStatus().equals("RETIRED")).findFirst()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "VEHICLE_NOT_FOUND", "There is no such vehicle."));
        if (!SENT.contains(car.verificationStatus())) {
            throw invalid("REGISTRATION_INCOMPLETE", "Send the papers and photos of the car first.");
        }
        cars.submit(vehicleId, owner.id());
        log("SHARED_CAR", vehicleId);
        return mine();
    }

    /** The owner as a driver of the own cars. */
    static Optional<Drivers.Driver> self(Drivers drivers, Owners.Owner owner) {
        return drivers.ofOwner(owner.id()).stream().filter(driver -> owner.userId().equals(driver.userId()) && driver.state() != DriverState.INACTIVE)
                .findFirst();
    }

    static Optional<String> emergencyPhone(JdbcClient jdbc, UUID userId) {
        return jdbc.sql("SELECT phone FROM cs_emergency_contacts WHERE user_id = ?").param(userId).query(String.class).optional();
    }

    private void log(String what, UUID id) {
        audit.record(new AuditRecorder.Entry(CurrentUser.id(), "OWNER", "SUBMIT", what, id, null, null));
    }

    private static ApiException invalid(String code, String message) {
        return new ApiException(HttpStatus.UNPROCESSABLE_CONTENT, code, message);
    }
}
