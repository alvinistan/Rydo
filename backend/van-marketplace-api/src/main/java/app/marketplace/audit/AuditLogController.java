package app.marketplace.audit;

import app.marketplace.audit.AuditLog.Filter;
import app.marketplace.audit.AuditLog.Group;
import app.marketplace.audit.AuditLog.Page;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.constraints.Size;
import java.nio.charset.StandardCharsets;
import java.time.LocalDate;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/admin")
@Tag(name = "Audit log, admin")
class AuditLogController {

    private final AuditLog log;

    AuditLogController(AuditLog log) {
        this.log = log;
    }

    @GetMapping("/audit-log")
    @Operation(operationId = "listAuditLog", summary = "What was changed, by whom and why, newest first")
    Page list(
            @RequestParam(required = false) @Size(max = 100) String text, @RequestParam(required = false) Group group,
            @RequestParam(required = false) LocalDate from, @RequestParam(required = false) LocalDate to,
            @RequestParam(required = false) @Size(max = 100) String before) {
        return log.page(new Filter(text, group, from, to), before);
    }

    @GetMapping(path = "/audit-log/file", produces = "text/csv")
    @Operation(operationId = "downloadAuditLog", summary = "The newest 10,000 of these entries as a file for a spreadsheet. The download is itself written to the log")
    ResponseEntity<byte[]> file(
            @RequestParam(required = false) @Size(max = 100) String text, @RequestParam(required = false) Group group,
            @RequestParam(required = false) LocalDate from, @RequestParam(required = false) LocalDate to) {
        return ResponseEntity.ok().contentType(new MediaType("text", "csv", StandardCharsets.UTF_8))
                .header(HttpHeaders.CONTENT_DISPOSITION, "attachment; filename=\"audit-log.csv\"")
                .header(HttpHeaders.CACHE_CONTROL, "no-store")
                .body(log.file(new Filter(text, group, from, to)).getBytes(StandardCharsets.UTF_8));
    }
}
