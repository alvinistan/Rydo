package app.marketplace.vehicles;

import app.marketplace.common.audit.AuditRecorder;
import app.marketplace.common.config.MarketplaceProperties;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.security.CurrentUser;
import app.marketplace.drivers.DriverLeft;
import app.marketplace.drivers.DriverState;
import app.marketplace.drivers.Drivers;
import app.marketplace.vehicles.VehicleDto.AssignInput;
import app.marketplace.vehicles.VehicleDto.View;
import java.time.OffsetDateTime;
import java.time.ZoneId;
import java.util.Map;
import java.util.UUID;
import org.springframework.context.event.EventListener;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Who usually drives a vehicle. This reserves nobody for a trip. The database refuses two main drivers for one vehicle at
 * a time, and one main driver for two vehicles.
 */
@Service
@Transactional
class VehicleDrivers {

    private final JdbcClient jdbc;
    private final Vehicles vehicles;
    private final Drivers drivers;
    private final AuditRecorder audit;
    private final ZoneId zone;

    VehicleDrivers(JdbcClient jdbc, Vehicles vehicles, Drivers drivers, AuditRecorder audit, MarketplaceProperties properties) {
        this.jdbc = jdbc;
        this.vehicles = vehicles;
        this.drivers = drivers;
        this.audit = audit;
        this.zone = properties.timeZone();
    }

    View assign(UUID vehicleId, String role, AssignInput input) {
        var vehicle = vehicles.ownForChange(vehicleId);
        var driver = drivers.ofOwner(vehicle.ownerId(), input.driverId());
        if (driver.state() == DriverState.SUSPENDED || driver.state() == DriverState.INACTIVE) {
            throw new ApiException(HttpStatus.CONFLICT, "DRIVER_NOT_AVAILABLE", "This driver is suspended or no longer works for you.");
        }
        var now = jdbc.sql("SELECT now()").query(OffsetDateTime.class).single();
        var from = input.from() == null || !input.from().isAfter(drivers.today()) ? now : input.from().atStartOfDay(zone).toOffsetDateTime();
        var until = input.until() == null ? null : input.until().plusDays(1).atStartOfDay(zone).toOffsetDateTime();
        if (until != null && !until.isAfter(from)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_CONTENT, "DATES_WRONG", "Check the two dates.");
        }
        // The vehicle first and then the driver, so that two vehicles that want one driver at the same moment wait for each other.
        jdbc.sql("SELECT 1 FROM vehicles WHERE id = ? FOR UPDATE").param(vehicleId).query(Integer.class).single();
        jdbc.sql("SELECT 1 FROM (SELECT pg_advisory_xact_lock(hashtextextended(?, 0))) x").param(driver.id().toString()).query(Integer.class).single();
        // The new choice wins: it ends what it replaces on this vehicle.
        end("vehicle_id = :vehicle AND (driver_id = :driver OR (:primary AND assignment_role = 'PRIMARY'))", from,
                Map.of("vehicle", vehicleId, "driver", driver.id(), "primary", role.equals("PRIMARY")));
        try {
            jdbc.sql("""
                    INSERT INTO vehicle_driver_assignments (owner_id, vehicle_id, driver_id, assignment_role, effective, assigned_by)
                    VALUES (:owner, :vehicle, :driver, :role, tstzrange(:from, :until), :user)
                    """).param("owner", vehicle.ownerId()).param("vehicle", vehicleId).param("driver", driver.id()).param("role", role)
                    .param("from", from).param("until", until, java.sql.Types.TIMESTAMP_WITH_TIMEZONE).param("user", CurrentUser.id()).update();
        } catch (DataIntegrityViolationException e) {
            throw new ApiException(
                    HttpStatus.CONFLICT, "DRIVER_HAS_VEHICLE", "This driver is the main driver of another vehicle at that time. Change that vehicle first.");
        }
        log(vehicleId, "ASSIGN_DRIVER", Map.of("driver", driver.id().toString(), "role", role));
        return vehicles.view(vehicleId);
    }

    View remove(UUID vehicleId, UUID assignmentId) {
        vehicles.ownForChange(vehicleId);
        var now = jdbc.sql("SELECT now()").query(OffsetDateTime.class).single();
        end("vehicle_id = :vehicle AND id = :id", now, Map.of("vehicle", vehicleId, "id", assignmentId));
        log(vehicleId, "END_DRIVER", Map.of("assignment", assignmentId.toString()));
        return vehicles.view(vehicleId);
    }

    @EventListener
    void on(DriverLeft event) {
        var now = jdbc.sql("SELECT now()").query(OffsetDateTime.class).single();
        end("driver_id = :driver", now, Map.of("driver", event.driverId()));
    }

    /** Assignments that never began are removed. Others end at this moment and stay in the history. */
    private void end(String which, OffsetDateTime at, Map<String, ?> values) {
        jdbc.sql("DELETE FROM vehicle_driver_assignments WHERE " + which + " AND lower(effective) >= :at").params(values).param("at", at).update();
        jdbc.sql("UPDATE vehicle_driver_assignments SET effective = tstzrange(lower(effective), :at) WHERE " + which + " AND effective @> :at")
                .params(values).param("at", at).update();
    }

    private void log(UUID id, String action, Map<String, ?> after) {
        audit.record(new AuditRecorder.Entry(CurrentUser.id(), "OWNER", action, "VEHICLE", id, null, after));
    }
}
