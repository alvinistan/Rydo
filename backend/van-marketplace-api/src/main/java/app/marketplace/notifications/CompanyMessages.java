package app.marketplace.notifications;

import app.marketplace.common.config.MarketplaceProperties;
import app.marketplace.common.error.ApiException;
import app.marketplace.drivers.DriverInvited;
import app.marketplace.owners.BankAccountSent;
import app.marketplace.trips.TripDriverChanged;
import app.marketplace.users.Accounts;
import java.time.ZoneId;
import java.time.format.DateTimeFormatter;
import java.util.Map;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Component;
import org.springframework.transaction.event.TransactionalEventListener;

/**
 * Text messages about companies and drivers. They go out after the change is saved. A message that cannot be sent never
 * undoes the change: the invitation also waits in the driver app for that number.
 */
@Component
class CompanyMessages {

    private static final Logger log = LoggerFactory.getLogger(CompanyMessages.class);

    private static final DateTimeFormatter DAY_AND_TIME = DateTimeFormatter.ofPattern("dd/MM HH:mm");

    private static final Map<String, String> INVITATION = Map.of(
            "en", "%s added you as a driver. Open the driver app and log in with this number.",
            "ta", "%s உங்களை ஓட்டுநராகச் சேர்த்துள்ளது. ஓட்டுநர் செயலியில் இந்த எண்ணால் உள்நுழையவும்.",
            "si", "%s ඔබව රියදුරෙකු ලෙස එක් කළා. රියදුරු යෙදුමට මෙම අංකයෙන් පිවිසෙන්න.");
    private static final Map<String, String> BANK_ACCOUNT = Map.of(
            "en", "New bank account ending %s was sent for your company. Not you? Contact support at once.",
            "ta", "உங்கள் நிறுவனத்திற்கு %s என முடியும் புதிய வங்கிக் கணக்கு அனுப்பப்பட்டது. நீங்கள் இல்லையெனில் உடனே அறிவிக்கவும்.",
            "si", "ඔබේ සමාගමට %s න් අවසන් නව බැංකු ගිණුමක් යවා ඇත. ඔබ නොවේ නම් වහාම දන්වන්න.");

    private static final Map<String, String> TRIP_GIVEN = Map.of(
            "en", "New trip for you: %s, %s, van %s.",
            "ta", "உங்களுக்குப் புதிய பயணம்: %s, %s, வேன் %s.",
            "si", "ඔබට නව ගමනක්: %s, %s, වෑන් %s.");
    private static final Map<String, String> TRIP_TAKEN = Map.of(
            "en", "This trip is no longer yours: %s, %s, van %s.",
            "ta", "இந்தப் பயணம் இனி உங்களுடையது அல்ல: %s, %s, வேன் %s.",
            "si", "මෙම ගමන තවදුරටත් ඔබට අයත් නැත: %s, %s, වෑන් %s.");
    private static final Map<String, String> TRIPS_GIVEN = Map.of(
            "en", "New trips for you: %s, %4$d trips, the first %2$s, van %3$s.",
            "ta", "உங்களுக்குப் புதிய பயணங்கள்: %s, %4$d பயணங்கள், முதலாவது %2$s, வேன் %3$s.",
            "si", "ඔබට නව ගමන්: %s, ගමන් %4$d, පළමුවැන්න %2$s, වෑන් %3$s.");
    private static final Map<String, String> TRIPS_TAKEN = Map.of(
            "en", "These trips are no longer yours: %s, %4$d trips, the first %2$s, van %3$s.",
            "ta", "இந்தப் பயணங்கள் இனி உங்களுடையவை அல்ல: %s, %4$d பயணங்கள், முதலாவது %2$s, வேன் %3$s.",
            "si", "මෙම ගමන් තවදුරටත් ඔබට අයත් නැත: %s, ගමන් %4$d, පළමුවැන්න %2$s, වෑන් %3$s.");

    private final SmsSender sms;
    private final Accounts accounts;
    private final ZoneId zone;

    CompanyMessages(SmsSender sms, Accounts accounts, MarketplaceProperties properties) {
        this.sms = sms;
        this.accounts = accounts;
        this.zone = properties.timeZone();
    }

    /** The driver may have no account yet, so the message is in the language of the company. */
    @TransactionalEventListener
    void on(DriverInvited event) {
        accounts.find(event.invitedBy()).ifPresent(owner -> send(event.phone(), INVITATION.get(owner.locale()).formatted(event.company())));
    }

    @TransactionalEventListener
    void on(BankAccountSent event) {
        accounts.find(event.userId()).ifPresent(owner -> send(owner.phone(), BANK_ACCOUNT.get(owner.locale()).formatted(event.lastDigits())));
    }

    @TransactionalEventListener
    void on(TripDriverChanged event) {
        var text = event.trips() == 1 ? (event.assigned() ? TRIP_GIVEN : TRIP_TAKEN) : (event.assigned() ? TRIPS_GIVEN : TRIPS_TAKEN);
        accounts.find(event.driverUserId()).ifPresent(driver -> send(driver.phone(), text.get(driver.locale()).formatted(
                event.route(driver.locale()), DAY_AND_TIME.format(event.departsAt().atZone(zone)), event.vehicle(), event.trips())));
    }

    private void send(String phone, String text) {
        try {
            sms.send(phone, text);
        } catch (ApiException e) {
            log.warn("A text message was not sent: {}", e.code());
        }
    }
}
