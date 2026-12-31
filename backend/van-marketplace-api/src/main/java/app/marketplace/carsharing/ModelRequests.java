package app.marketplace.carsharing;

import app.marketplace.common.audit.AuditRecorder;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.security.CurrentUser;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Car models that an owner did not find in the list. An admin adds them to the vehicle catalogue. */
@Service
@Transactional
class ModelRequests {

    private static final int MAX_OPEN = 3;

    @Schema(name = "ModelRequestStatus")
    enum Status { OPEN, ADDED, REFUSED }

    @Schema(name = "ModelRequestInput")
    record Input(@Schema(example = "Toyota Aqua, 2015") @NotBlank @Size(min = 2, max = 100) String model) {}

    @Schema(name = "ModelRequestDecision")
    record Decision(@Schema(description = "True when the model is in the list now") @NotNull Boolean added) {}

    @Schema(name = "ModelRequest")
    record View(@NotNull UUID id, @NotNull String model, @NotNull Status status, @NotNull Instant sentAt) {}

    private final JdbcClient jdbc;
    private final AuditRecorder audit;

    ModelRequests(JdbcClient jdbc, AuditRecorder audit) {
        this.jdbc = jdbc;
        this.audit = audit;
    }

    @Transactional(readOnly = true)
    List<View> mine() {
        return list("user_id = ? ORDER BY created_at DESC LIMIT 5", CurrentUser.id());
    }

    List<View> add(String model) {
        var userId = CurrentUser.id();
        // Two quick clicks take turns here.
        jdbc.sql("SELECT 1 FROM users WHERE id = ? FOR NO KEY UPDATE").param(userId).query(Integer.class).single();
        if (jdbc.sql("SELECT count(*) FROM cs_model_requests WHERE user_id = ? AND status = 'OPEN'").param(userId).query(Integer.class).single() >= MAX_OPEN) {
            throw new ApiException(HttpStatus.TOO_MANY_REQUESTS, "TOO_MANY_ATTEMPTS", "Please wait until we have answered your other requests.");
        }
        var id = jdbc.sql("INSERT INTO cs_model_requests (user_id, model) VALUES (?, ?) RETURNING id").params(userId, model.trim()).query(UUID.class).single();
        audit.record(new AuditRecorder.Entry(userId, "USER", "CREATE", "MODEL_REQUEST", id, null, null));
        return mine();
    }

    /** The oldest first. */
    @Transactional(readOnly = true)
    List<View> open() {
        return list("status = ? ORDER BY created_at LIMIT 500", "OPEN");
    }

    List<View> decide(UUID id, boolean added) {
        var status = added ? Status.ADDED : Status.REFUSED;
        if (jdbc.sql("UPDATE cs_model_requests SET status = ?, decided_by = ?, decided_at = now() WHERE id = ? AND status = 'OPEN'")
                .params(status.name(), CurrentUser.id(), id).update() == 0) {
            throw new ApiException(HttpStatus.CONFLICT, "ALREADY_DECIDED", "This was decided already.");
        }
        audit.record(new AuditRecorder.Entry(CurrentUser.id(), "ADMIN", status.name(), "MODEL_REQUEST", id, null, null));
        return open();
    }

    private List<View> list(String condition, Object value) {
        return jdbc.sql("SELECT * FROM cs_model_requests WHERE " + condition).param(value).query((row, n) -> new View(
                row.getObject("id", UUID.class), row.getString("model"), Status.valueOf(row.getString("status")),
                row.getObject("created_at", OffsetDateTime.class).toInstant())).list();
    }
}
