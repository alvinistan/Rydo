package app.marketplace.drivers;

import app.marketplace.common.audit.AuditRecorder;
import app.marketplace.common.config.MarketplaceProperties;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.security.CurrentUser;
import app.marketplace.common.security.RoleGrants;
import app.marketplace.drivers.DriverDto.Invitation;
import app.marketplace.drivers.DriverDto.Leave;
import app.marketplace.drivers.DriverDto.LeaveInput;
import app.marketplace.drivers.DriverDto.OwnerView;
import app.marketplace.owners.Owners;
import java.sql.SQLException;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.List;
import java.util.UUID;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** What a company does with its drivers. */
@Service
@Transactional
class CompanyDrivers {

    private static final int INVITATIONS_PER_DAY = 20;

    private final JdbcClient jdbc;
    private final Owners owners;
    private final Drivers drivers;
    private final RoleGrants roles;
    private final AuditRecorder audit;
    private final ApplicationEventPublisher events;
    private final ZoneId zone;

    CompanyDrivers(
            JdbcClient jdbc, Owners owners, Drivers drivers, RoleGrants roles, AuditRecorder audit, ApplicationEventPublisher events,
            MarketplaceProperties properties) {
        this.jdbc = jdbc;
        this.owners = owners;
        this.drivers = drivers;
        this.roles = roles;
        this.audit = audit;
        this.events = events;
        this.zone = properties.timeZone();
    }

    @Transactional(readOnly = true)
    List<OwnerView> list() {
        var owner = owners.current();
        return drivers.ofOwner(owner.id()).stream().map(driver -> view(owner, driver)).toList();
    }

    @Transactional(readOnly = true)
    OwnerView get(UUID id) {
        var owner = owners.current();
        return view(owner, drivers.ofOwner(owner.id(), id));
    }

    OwnerView invite(Invitation input) {
        var owner = owners.currentForChange();
        var today = jdbc.sql("SELECT count(*) FROM drivers WHERE owner_id = ? AND created_at > now() - interval '1 day'").param(owner.id())
                .query(Integer.class).single();
        if (today >= INVITATIONS_PER_DAY) {
            throw new ApiException(HttpStatus.TOO_MANY_REQUESTS, "TOO_MANY_ATTEMPTS", "Too many invitations today. Please try again tomorrow.");
        }
        UUID id;
        try {
            id = jdbc.sql("INSERT INTO drivers (owner_id, full_name, phone) VALUES (?, ?, ?) RETURNING id")
                    .params(owner.id(), input.fullName().trim(), input.phone()).query(UUID.class).single();
        } catch (DataIntegrityViolationException e) {
            throw new ApiException(
                    HttpStatus.CONFLICT, "DRIVER_HAS_COMPANY", "This number is already a driver, here or at another company, which must remove them first.");
        }
        log(id, "INVITE");
        events.publishEvent(new DriverInvited(input.phone(), owner.displayName(), owner.userId()));
        return get(id);
    }

    /** The record stays, because earlier trips point to it. The person can then join another company. */
    void remove(UUID id) {
        var driver = drivers.ofOwner(owners.currentForChange().id(), id);
        // A suspended person must not get free of the suspension by changing the company.
        if (driver.state() == DriverState.SUSPENDED) {
            throw new ApiException(HttpStatus.CONFLICT, "DRIVER_SUSPENDED", "This driver is suspended. Please contact support.");
        }
        jdbc.sql("UPDATE drivers SET account_status = 'INACTIVE', updated_at = now() WHERE id = ?").param(id).update();
        if (driver.userId() != null) {
            roles.withdraw(driver.userId(), "DRIVER");
        }
        log(id, "REMOVE");
        events.publishEvent(new DriverLeft(id));
    }

    OwnerView addLeave(UUID id, LeaveInput input) {
        var driver = drivers.ofOwner(owners.currentForChange().id(), id);
        saveLeave(driver.id(), input);
        return get(id);
    }

    OwnerView removeLeave(UUID id, UUID leaveId) {
        var driver = drivers.ofOwner(owners.currentForChange().id(), id);
        jdbc.sql("DELETE FROM driver_unavailability WHERE id = ? AND driver_id = ?").params(leaveId, driver.id()).update();
        log(id, "REMOVE_LEAVE");
        return get(id);
    }

    private void saveLeave(UUID driverId, LeaveInput input) {
        if (input.to().isBefore(input.from()) || input.to().isBefore(LocalDate.now(zone)) || input.from().plusYears(1).isBefore(input.to())) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_CONTENT, "DATES_WRONG", "Check the two dates.");
        }
        try {
            jdbc.sql("INSERT INTO driver_unavailability (driver_id, period, reason, created_by) VALUES (?, tstzrange(?, ?), ?, ?)")
                    .params(driverId, input.from().atStartOfDay(zone).toOffsetDateTime(), input.to().plusDays(1).atStartOfDay(zone).toOffsetDateTime(),
                            input.reason(), CurrentUser.id())
                    .update();
        } catch (DataIntegrityViolationException e) {
            // Two absences overlap by a constraint, an absence and a trip by a rule of the database.
            if (e.getMostSpecificCause() instanceof SQLException cause && "23514".equals(cause.getSQLState())) {
                throw new ApiException(HttpStatus.CONFLICT, "DRIVER_HAS_TRIPS", "The driver has a trip on these days. Give it to another driver first.");
            }
            throw new ApiException(HttpStatus.CONFLICT, "LEAVE_OVERLAPS", "The driver is away on some of these days already.");
        }
        log(driverId, "ADD_LEAVE");
    }

    List<Leave> leave(UUID driverId) {
        return jdbc.sql("SELECT id, lower(period) AS starts, upper(period) AS ends, reason FROM driver_unavailability WHERE driver_id = ? AND upper(period) > now() ORDER BY 2")
                .param(driverId)
                .query((row, n) -> new Leave(
                        row.getObject("id", UUID.class), row.getTimestamp("starts").toInstant().atZone(zone).toLocalDate(),
                        row.getTimestamp("ends").toInstant().atZone(zone).toLocalDate().minusDays(1), row.getString("reason")))
                .list();
    }

    private OwnerView view(Owners.Owner owner, Drivers.Driver driver) {
        return new OwnerView(
                driver.id(), driver.fullName(), driver.phone(), driver.userId() != null, owner.userId().equals(driver.userId()),
                driver.verificationStatus(), driver.state(), driver.licenceExpiresOn(), driver.mayDriveOn(drivers.today()), leave(driver.id()));
    }

    private void log(UUID id, String action) {
        audit.record(new AuditRecorder.Entry(CurrentUser.id(), "OWNER", action, "DRIVER", id, null, null));
    }
}
