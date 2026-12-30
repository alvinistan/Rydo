package app.marketplace.vehicles;

import app.marketplace.common.error.ApiException;
import java.util.Locale;
import java.util.regex.Pattern;
import org.springframework.http.HttpStatus;

/** Number plates of Sri Lanka in one spelling, so that "wp pa 1234", "PA1234" and "PA-1234" are one vehicle. */
final class RegistrationNumber {

    /** The province in front can change when a vehicle is sold, so it is not part of the number. */
    private static final Pattern FORM = Pattern.compile("(?:WP|CP|SP|NP|EP|NW|NC|UP|SG)?([A-Z]{2,3}|[0-9]{1,3}|[0-9]{1,2}SRI)([0-9]{4})");

    private RegistrationNumber() {}

    static String normal(String text) {
        var match = FORM.matcher(text.toUpperCase(Locale.ROOT).replaceAll("[^A-Z0-9]", ""));
        if (!match.matches()) {
            throw new ApiException(
                    HttpStatus.UNPROCESSABLE_CONTENT, "REGISTRATION_NUMBER_WRONG", "Enter the number as on the plate, for example PA-1234.");
        }
        return match.group(1) + "-" + match.group(2);
    }
}
