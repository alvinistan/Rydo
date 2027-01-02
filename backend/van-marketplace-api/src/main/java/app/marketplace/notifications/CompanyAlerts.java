package app.marketplace.notifications;

import app.marketplace.common.security.CurrentUser;
import app.marketplace.owners.Owners;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotNull;
import java.util.Arrays;
import java.util.EnumSet;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** A company can switch some notifications off. All others, such as those about money and emergencies, are always sent. */
@Service
@Transactional
class CompanyAlerts {

    @Schema(name = "CompanyAlertTopic", enumAsRef = true)
    enum Topic { BOOKINGS, FEW_BOOKINGS, HIRE_REQUESTS, PAPERS, REVIEWS }

    @Schema(name = "CompanyAlertChoice")
    record Choice(@Schema(description = "What the company wants to be told about") @NotNull Set<@NotNull Topic> topics) {}

    private static final Set<Topic> USUAL = EnumSet.complementOf(EnumSet.of(Topic.REVIEWS));
    private static final Map<String, Topic> OF_CODE = Map.of(
            "SEATS_BOOKED", Topic.BOOKINGS, "VAN_HIRED", Topic.BOOKINGS, "BOOKING_GIVEN_UP", Topic.BOOKINGS, "FEW_BOOKINGS", Topic.FEW_BOOKINGS,
            "HIRE_REQUEST", Topic.HIRE_REQUESTS, "PAPER_ENDING", Topic.PAPERS, "REVIEW_WRITTEN", Topic.REVIEWS);

    private final JdbcClient jdbc;
    private final Owners owners;

    CompanyAlerts(JdbcClient jdbc, Owners owners) {
        this.jdbc = jdbc;
        this.owners = owners;
    }

    @Transactional(readOnly = true)
    Choice mine() {
        return new Choice(of(owners.current().userId()));
    }

    Choice choose(Choice choice) {
        var user = owners.current().userId();
        jdbc.sql("""
                INSERT INTO company_alerts (user_id, topics) VALUES (:user, string_to_array(:topics, ','))
                ON CONFLICT (user_id) DO UPDATE SET topics = excluded.topics, updated_at = now()
                """).param("user", user).param("topics", choice.topics().stream().sorted().map(Enum::name).collect(Collectors.joining(","))).update();
        return new Choice(of(user));
    }

    boolean wants(UUID userId, String code) {
        var topic = OF_CODE.get(code);
        return topic == null || of(userId).contains(topic);
    }

    private Set<Topic> of(UUID userId) {
        return jdbc.sql("SELECT array_to_string(topics, ',') FROM company_alerts WHERE user_id = ?").param(userId).query(String.class).optional()
                .map(text -> Arrays.stream(text.split(",")).filter(word -> !word.isEmpty()).map(Topic::valueOf)
                        .collect(Collectors.toCollection(() -> EnumSet.noneOf(Topic.class))))
                .map(topics -> (Set<Topic>) topics).orElse(USUAL);
    }
}
