package app.marketplace.common.logging;

import java.util.regex.Pattern;

/** Hides personal data and secrets that reach a log line or an audit record by mistake. */
public final class SensitiveText {

    private static final Pattern TOKEN =
            Pattern.compile("(?i)(bearer\\s+)[A-Za-z0-9._~+/=-]+|\\beyJ[A-Za-z0-9_-]+\\.[A-Za-z0-9_-]+\\.[A-Za-z0-9_-]*");
    /** +94771234567, 94771234567 or 0771234567, also written with spaces or dashes. */
    private static final Pattern PHONE = Pattern.compile("(?<![\\w-])(?:\\+?94|0)[ -]?\\d{2}[ -]?\\d{3}[ -]?\\d{2}(\\d{2})(?![\\w-])");
    /** Sri Lankan identity card numbers: nine digits and a letter, or twelve digits. */
    private static final Pattern NIC = Pattern.compile("(?<![\\w-])(?:\\d{9}[vVxX]|(?:19|20)\\d{10})(?![\\w-])");
    private static final Pattern EMAIL = Pattern.compile("[\\w.+-]+@([\\w-]+\\.[\\w.-]+)");

    private SensitiveText() {}

    public static String mask(String text) {
        if (text == null) {
            return null;
        }
        var masked = TOKEN.matcher(text).replaceAll(m -> m.group(1) == null ? "[token]" : m.group(1) + "[token]");
        masked = PHONE.matcher(masked).replaceAll("[phone ..$1]");
        masked = NIC.matcher(masked).replaceAll("[nic]");
        return EMAIL.matcher(masked).replaceAll("[email]@$1");
    }
}
