package app.marketplace.notifications;

import app.marketplace.common.error.ApiException;
import app.marketplace.drivers.DriverInvited;
import app.marketplace.owners.BankAccountSent;
import app.marketplace.users.Accounts;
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

    private static final Map<String, String> INVITATION = Map.of(
            "en", "%s added you as a driver. Open the driver app and log in with this number.",
            "ta", "%s உங்களை ஓட்டுநராகச் சேர்த்துள்ளது. ஓட்டுநர் செயலியில் இந்த எண்ணால் உள்நுழையவும்.",
            "si", "%s ඔබව රියදුරෙකු ලෙස එක් කළා. රියදුරු යෙදුමට මෙම අංකයෙන් පිවිසෙන්න.");
    private static final Map<String, String> BANK_ACCOUNT = Map.of(
            "en", "New bank account ending %s was sent for your company. Not you? Contact support at once.",
            "ta", "உங்கள் நிறுவனத்திற்கு %s என முடியும் புதிய வங்கிக் கணக்கு அனுப்பப்பட்டது. நீங்கள் இல்லையெனில் உடனே அறிவிக்கவும்.",
            "si", "ඔබේ සමාගමට %s න් අවසන් නව බැංකු ගිණුමක් යවා ඇත. ඔබ නොවේ නම් වහාම දන්වන්න.");

    private final SmsSender sms;
    private final Accounts accounts;

    CompanyMessages(SmsSender sms, Accounts accounts) {
        this.sms = sms;
        this.accounts = accounts;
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

    private void send(String phone, String text) {
        try {
            sms.send(phone, text);
        } catch (ApiException e) {
            log.warn("A text message was not sent: {}", e.code());
        }
    }
}
