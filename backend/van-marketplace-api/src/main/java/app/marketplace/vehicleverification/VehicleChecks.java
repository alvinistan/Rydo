package app.marketplace.vehicleverification;

import app.marketplace.common.CheckOutcome;
import app.marketplace.common.Checks;
import app.marketplace.common.Checks.HistoryEntry;
import app.marketplace.common.audit.AuditRecorder;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.security.CurrentUser;
import app.marketplace.vehicles.VehicleDto.LayoutVersion;
import app.marketplace.vehicles.VehicleDto.View;
import app.marketplace.vehicles.VehicleReview;
import app.marketplace.vehicles.VehicleSubmitted;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.time.Instant;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.context.event.EventListener;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The check of a vehicle, above all the number of seats that may be sold. */
@Service
@Transactional
class VehicleChecks {

    @Schema(name = "VehicleSummary")
    record Summary(
            @NotNull UUID id, @NotNull String title, @NotNull String registrationNumber, @NotNull String company, @NotNull Integer declaredSeats,
            Integer verifiedSeats, @NotNull String verificationStatus, @NotNull String operatingStatus,
            @Schema(description = "New papers of an approved vehicle") @NotNull Boolean renewal, Instant submittedAt,
            @NotNull UUID companyId, @Schema(description = "When a paper ends in the next 30 days without a newer one") LocalDate paperEnds) {}

    @Schema(name = "VehicleCheck")
    record Detail(@NotNull View vehicle, @NotNull String company, @NotNull List<HistoryEntry> history,
            @Schema(description = "The seat layouts that the vehicle has had, newest first") @NotNull List<LayoutVersion> layouts) {}

    @Schema(name = "VehicleDecision")
    enum Decision { APPROVE, MORE_INFO, REJECT, SUSPEND, RESTORE }

    @Schema(name = "VehicleDecisionInput")
    record DecisionInput(
            @NotNull Decision decision, @Schema(description = "Sent to the company. Needed for all but APPROVE and RESTORE") @Size(max = 500) String message,
            @Schema(description = "For the first approval: the number printed on the registration") @Min(1) @Max(61) Integer printedSeats,
            @Schema(description = "Whether the printed number counts the driver") Boolean printedNumberCountsDriver,
            @Schema(description = "For the first approval: passenger seats that may be sold, without the driver") @Min(1) @Max(60) Integer verifiedSeats,
            @Schema(description = "Papers that the admin has looked at and accepts") List<@NotNull UUID> acceptedDocuments,
            @Schema(description = "Papers that must be sent again") List<@NotNull UUID> refusedDocuments) {}

    private final JdbcClient jdbc;
    private final VehicleReview review;
    private final AuditRecorder audit;
    private final ApplicationEventPublisher events;

    VehicleChecks(JdbcClient jdbc, VehicleReview review, AuditRecorder audit, ApplicationEventPublisher events) {
        this.jdbc = jdbc;
        this.review = review;
        this.audit = audit;
        this.events = events;
    }

    @EventListener
    void on(VehicleSubmitted event) {
        jdbc.sql("INSERT INTO vehicle_verification_history (vehicle_id, from_status, to_status, declared_passenger_seats) VALUES (?, ?, 'PENDING', ?)")
                .params(event.vehicleId(), event.fromStatus(), event.declaredSeats()).update();
    }

    @Transactional(readOnly = true)
    List<Summary> list() {
        var ending = review.endingPapers();
        return review.list().stream().map(item -> new Summary(
                item.id(), item.title(), item.registrationNumber(), item.company(), item.declaredSeats(), item.verifiedSeats(), item.verificationStatus(),
                item.operatingStatus(), item.waits() && item.verificationStatus().equals("VERIFIED"),
                item.submittedAt() == null ? null : item.submittedAt().toInstant(), item.ownerId(), ending.get(item.id()))).toList();
    }

    Detail detail(UUID id) {
        var vehicle = review.get(id);
        audit.record(new AuditRecorder.Entry(CurrentUser.id(), "ADMIN", "VIEW", "VEHICLE", id, null, null));
        return new Detail(vehicle, review.company(vehicle), jdbc.sql("""
                SELECT h.from_status, h.to_status, h.reason, coalesce(u.full_name, u.email) AS name, h.created_at
                FROM vehicle_verification_history h LEFT JOIN users u ON u.id = h.decided_by WHERE h.vehicle_id = ? ORDER BY h.created_at DESC
                """).param(id).query((row, n) -> new HistoryEntry(
                        row.getString("from_status"), row.getString("to_status"), row.getString("reason"), row.getString("name"),
                        row.getObject("created_at", OffsetDateTime.class).toInstant())).list(), review.layouts(id));
    }

    Detail decide(UUID id, DecisionInput input) {
        var before = review.lock(id);
        var decision = input.decision();
        if (decision != Decision.APPROVE && decision != Decision.RESTORE) {
            Checks.requireMessage(input.message());
        }
        var accepted = input.acceptedDocuments() == null ? List.<UUID>of() : input.acceptedDocuments();
        var refused = input.refusedDocuments() == null ? List.<UUID>of() : input.refusedDocuments();
        var waits = before.verificationStatus().equals("PENDING") || before.renewal();
        var suspended = before.operatingStatus().equals("SUSPENDED");
        var after = switch (decision) {
            case APPROVE -> {
                Checks.requirePossible(waits && refused.isEmpty());
                if (before.renewal()) {
                    yield review.approveRenewal(id, accepted);
                }
                if (input.printedSeats() == null || input.printedNumberCountsDriver() == null || input.verifiedSeats() == null) {
                    throw new ApiException(HttpStatus.UNPROCESSABLE_CONTENT, "SEATS_NEEDED", "Enter the seats that you see on the registration.");
                }
                yield review.approve(
                        id, input.printedSeats() - (input.printedNumberCountsDriver() ? 1 : 0), input.printedNumberCountsDriver(), input.verifiedSeats(),
                        accepted);
            }
            case MORE_INFO, REJECT -> {
                Checks.requirePossible(waits);
                yield review.refuse(id, decision == Decision.REJECT, input.message(), refused);
            }
            case SUSPEND, RESTORE -> {
                Checks.requirePossible(suspended == (decision == Decision.RESTORE));
                yield review.suspend(id, decision == Decision.SUSPEND, input.message());
            }
        };
        var from = suspended ? "SUSPENDED" : before.verificationStatus();
        var to = after.operatingStatus().equals("SUSPENDED") ? "SUSPENDED" : after.verificationStatus();
        jdbc.sql("""
                INSERT INTO vehicle_verification_history (vehicle_id, from_status, to_status, declared_passenger_seats, document_passenger_seats,
                  verified_passenger_seats, reason, decided_by) VALUES (?, ?, ?, ?, ?, ?, ?, ?)
                """).params(id, from, to, after.declaredSeats(), after.documentSeats(), after.verifiedSeats(), input.message(), CurrentUser.id()).update();
        audit.record(new AuditRecorder.Entry(CurrentUser.id(), "ADMIN", decision.name(), "VEHICLE", id, Map.of("status", from), AuditRecorder.decided(to, input.message())));
        events.publishEvent(new VehicleChecked(id, before.companyId(), before.registrationNumber(), CheckOutcome.of(decision), input.message()));
        return detail(id);
    }
}
