package app.marketplace.settlements;

import java.time.DayOfWeek;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.Map;

/** On which days a payout rule pays. */
final class PayoutDays {

    /** A Monday. Every second week is counted from here, so that all servers agree. */
    private static final LocalDate FIRST_WEEK = LocalDate.of(2026, 12, 28);

    private PayoutDays() {}

    static boolean pays(Map<String, Object> rule, LocalDate day) {
        return switch ((String) rule.get("frequency")) {
            case "DAILY" -> true;
            case "WEEKLY" -> isWeekday(rule, day);
            case "FORTNIGHTLY" -> isWeekday(rule, day)
                    && Math.floorMod(ChronoUnit.WEEKS.between(FIRST_WEEK, day.with(DayOfWeek.MONDAY)), 2) == 0;
            case "MONTHLY" -> day.getDayOfMonth() == number(rule, "dayOfMonth");
            default -> throw new IllegalStateException("Unknown payout rhythm " + rule.get("frequency"));
        };
    }

    /** The first payout day on or after this day. */
    static LocalDate next(Map<String, Object> rule, LocalDate from) {
        return from.datesUntil(from.plusDays(62)).filter(day -> pays(rule, day)).findFirst().orElseThrow();
    }

    private static boolean isWeekday(Map<String, Object> rule, LocalDate day) {
        return day.getDayOfWeek().getValue() == number(rule, "weekday");
    }

    private static int number(Map<String, Object> rule, String field) {
        return ((Number) rule.get(field)).intValue();
    }
}
