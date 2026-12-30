package app.marketplace.settlements;

import static org.assertj.core.api.Assertions.assertThat;

import java.time.LocalDate;
import java.util.Map;
import org.junit.jupiter.api.Test;

class PayoutDaysTest {

    private static final LocalDate THURSDAY = LocalDate.of(2026, 12, 31);

    @Test
    void theNextPayoutDay() {
        assertThat(PayoutDays.next(Map.of("frequency", "WEEKLY", "weekday", 5), THURSDAY)).isEqualTo("2027-01-01");
        assertThat(PayoutDays.next(Map.of("frequency", "WEEKLY", "weekday", 4), THURSDAY)).isEqualTo("2026-12-31");
        assertThat(PayoutDays.next(Map.of("frequency", "DAILY"), THURSDAY)).isEqualTo("2026-12-31");
        assertThat(PayoutDays.next(Map.of("frequency", "MONTHLY", "dayOfMonth", 28), THURSDAY)).isEqualTo("2027-01-28");
        var everySecond = Map.<String, Object>of("frequency", "FORTNIGHTLY", "weekday", 5);
        var first = PayoutDays.next(everySecond, THURSDAY);
        assertThat(first).isEqualTo("2027-01-01");
        assertThat(PayoutDays.next(everySecond, first.plusDays(1))).isEqualTo("2027-01-15");
    }

    @Test
    void namesDoNotBecomeFormulas() {
        assertThat(BankTransfers.cell("=1+1")).isEqualTo("'=1+1");
        assertThat(BankTransfers.cell("Nila, \"Travels\"")).isEqualTo("\"Nila, \"\"Travels\"\"\"");
        assertThat(BankTransfers.cell("Nila Travels")).isEqualTo("Nila Travels");
    }
}
