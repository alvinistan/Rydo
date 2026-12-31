package app.marketplace.notifications;

import app.marketplace.bookings.BookingCancelled;
import app.marketplace.bookings.BookingConfirmed;
import app.marketplace.bookings.BookingMissed;
import app.marketplace.bookings.BookingMoved;
import app.marketplace.carsharing.CarBookingCancelled;
import app.marketplace.carsharing.CarBookingConfirmed;
import app.marketplace.carsharing.CarOfferMoved;
import app.marketplace.carsharing.CarTripMoved;
import app.marketplace.common.config.MarketplaceProperties;
import app.marketplace.common.error.ApiException;
import app.marketplace.drivers.DriverInvited;
import app.marketplace.owners.BankAccountSent;
import app.marketplace.payments.CashCollected;
import app.marketplace.privatehire.ChargeAsked;
import app.marketplace.trips.TripDriverChanged;
import app.marketplace.users.Accounts;
import java.math.BigDecimal;
import java.text.DecimalFormat;
import java.text.DecimalFormatSymbols;
import java.time.ZoneId;
import java.time.format.DateTimeFormatter;
import java.util.Locale;
import java.util.Map;
import java.util.Objects;
import java.util.stream.Collectors;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Component;
import org.springframework.transaction.event.TransactionalEventListener;

/**
 * Text messages about companies, drivers and bookings. They go out after the change is saved. A message that cannot be sent never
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

    private static final Map<String, String> VAN_BOOKED = Map.of(
            "en", "Booking %s is confirmed: %s, pickup %s, the full van %s. Your ticket is in the app.",
            "ta", "முன்பதிவு %s உறுதியானது: %s, ஏறும் நேரம் %s, முழு வேன் %s. உங்கள் டிக்கெட் செயலியில் உள்ளது.",
            "si", "වෙන්කිරීම %s තහවුරුයි: %s, නැගීමේ වේලාව %s, සම්පූර්ණ වෑන් %s. ඔබේ ටිකට් පත යෙදුමේ ඇත.");
    private static final Map<String, String> BOOKED = Map.of(
            "en", "Booking %s is confirmed: %s, pickup %s, van %s, seats %s. Your tickets are in the app.",
            "ta", "முன்பதிவு %s உறுதியானது: %s, ஏறும் நேரம் %s, வேன் %s, இருக்கைகள் %s. உங்கள் டிக்கெட்டுகள் செயலியில் உள்ளன.",
            "si", "වෙන්කිරීම %s තහවුරුයි: %s, නැගීමේ වේලාව %s, වෑන් %s, ආසන %s. ඔබේ ටිකට් යෙදුමේ ඇත.");

    private static final Map<String, String> MOVED = Map.of(
            "en", "Your van has changed. Booking %s: %s with %s, van %s, pickup %s, seats %s. You pay nothing extra. Say no in the app before %s.",
            "ta", "உங்கள் வேன் மாறியுள்ளது. முன்பதிவு %s: %s, %s, வேன் %s, ஏறும் நேரம் %s, இருக்கைகள் %s. கூடுதல் கட்டணம் இல்லை. வேண்டாமெனில் %s க்கு முன் செயலியில் தெரிவிக்கவும்.",
            "si", "ඔබේ වෑන් රථය වෙනස් වී ඇත. වෙන්කිරීම %s: %s, %s, වෑන් %s, නැගීමේ වේලාව %s, ආසන %s. අමතර ගෙවීමක් නැත. එපා නම් %s ට පෙර යෙදුමෙන් දන්වන්න.");

    private static final Map<String, String> CAR_BOOKED = Map.of(
            "en", "Booking %s is confirmed: %s, pickup %s, car %s, seats %s. Your ticket is in the app.",
            "ta", "முன்பதிவு %s உறுதியானது: %s, ஏறும் நேரம் %s, கார் %s, இருக்கைகள் %s. உங்கள் டிக்கெட் செயலியில் உள்ளது.",
            "si", "වෙන්කිරීම %s තහවුරුයි: %s, නැගීමේ වේලාව %s, කාරය %s, ආසන %s. ඔබේ ටිකට් පත යෙදුමේ ඇත.");
    private static final Map<String, String> SEATS_SOLD = Map.of(
            "en", "Seats in your car are booked and paid: %s, pickup %s, seats %s. Booking %s.",
            "ta", "உங்கள் காரில் இருக்கைகள் முன்பதிவாகி பணம் செலுத்தப்பட்டது: %s, ஏறும் நேரம் %s, இருக்கைகள் %s. முன்பதிவு %s.",
            "si", "ඔබේ කාරයේ ආසන වෙන් කර ගෙවා ඇත: %s, නැගීමේ වේලාව %s, ආසන %s. වෙන්කිරීම %s.");

    /** Route, day and time, seats, price for a seat, until when. */
    private static final Map<String, String> OFFER_NEW = Map.of(
            "en", "New price offer for %s, %s: %s seat(s) at LKR %s each. Answer by %s in the app.",
            "ta", "%s, %s பயணத்திற்குப் புதிய விலை முன்மொழிவு: %s இருக்கை(கள்), ஒன்றுக்கு LKR %s. %s க்குள் செயலியில் பதிலளிக்கவும்.",
            "si", "%s, %s ගමනට නව මිල යෝජනාවක්: ආසන %s, එකකට LKR %s. %s ට පෙර යෙදුමෙන් පිළිතුරු දෙන්න.");
    private static final Map<String, String> OFFER_COUNTERED = Map.of(
            "en", "You got another price for %s, %s: %s seat(s) at LKR %s each. Answer by %s in the app.",
            "ta", "%s, %s பயணத்திற்கு வேறொரு விலை வந்துள்ளது: %s இருக்கை(கள்), ஒன்றுக்கு LKR %s. %s க்குள் செயலியில் பதிலளிக்கவும்.",
            "si", "%s, %s ගමනට වෙනත් මිලක් ලැබුණා: ආසන %s, එකකට LKR %s. %s ට පෙර යෙදුමෙන් පිළිතුරු දෙන්න.");
    private static final Map<String, String> OFFER_ACCEPTED = Map.of(
            "en", "The owner accepts your price for %s, %s: %s seat(s) at LKR %s each. Book and pay by %s. Until then the seats stay open to others.",
            "ta", "%s, %s பயணத்திற்கான உங்கள் விலையை உரிமையாளர் ஏற்றார்: %s இருக்கை(கள்), ஒன்றுக்கு LKR %s. %s க்குள் பணம் செலுத்தவும். அதுவரை இருக்கைகள் மற்றவர்களுக்கும் திறந்திருக்கும்.",
            "si", "%s, %s ගමන සඳහා ඔබේ මිල හිමිකරු පිළිගත්තා: ආසන %s, එකකට LKR %s. %s ට පෙර ගෙවන්න. එතෙක් ආසන අන් අයටද විවෘතයි.");
    private static final Map<String, String> OFFER_ACCEPTED_BY_PASSENGER = Map.of(
            "en", "The passenger accepts your price for %s, %s: %s seat(s) at LKR %s each. You get a message when they have paid.",
            "ta", "%s, %s பயணத்திற்கான உங்கள் விலையைப் பயணி ஏற்றார்: %s இருக்கை(கள்), ஒன்றுக்கு LKR %s. பணம் செலுத்தியதும் செய்தி வரும்.",
            "si", "%s, %s ගමන සඳහා ඔබේ මිල මගියා පිළිගත්තා: ආසන %s, එකකට LKR %s. ගෙවූ පසු පණිවිඩයක් ලැබේ.");
    private static final Map<String, String> OFFER_REFUSED = Map.of(
            "en", "Your price for %s, %s was refused: %s seat(s) at LKR %s each.",
            "ta", "%s, %s பயணத்திற்கான உங்கள் விலை மறுக்கப்பட்டது: %s இருக்கை(கள்), ஒன்றுக்கு LKR %s.",
            "si", "%s, %s ගමන සඳහා ඔබේ මිල ප්‍රතික්ෂේප විය: ආසන %s, එකකට LKR %s.");

    private static final Map<String, String> TRIP_CANCELLED = Map.of(
            "en", "%s cancelled your trip %s, %s. Booking %s: you get LKR %s back, the whole price.",
            "ta", "%s உங்கள் பயணத்தை ரத்து செய்துள்ளது: %s, %s. முன்பதிவு %s: முழுத் தொகையான LKR %s உங்களுக்குத் திரும்பக் கிடைக்கும்.",
            "si", "%s ඔබේ ගමන අවලංගු කළා: %s, %s. වෙන්කිරීම %s: සම්පූර්ණ මුදල වන LKR %s ඔබට ආපසු ලැබේ.");

    private static final Map<String, String> CAR_TRIP_CANCELLED = Map.of(
            "en", "The car owner cancelled your trip %s, %s. Booking %s: you get LKR %s back, everything you paid.",
            "ta", "கார் உரிமையாளர் உங்கள் பயணத்தை ரத்து செய்துள்ளார்: %s, %s. முன்பதிவு %s: நீங்கள் செலுத்திய முழுத் தொகையான LKR %s திரும்பக் கிடைக்கும்.",
            "si", "කාරයේ හිමිකරු ඔබේ ගමන අවලංගු කළා: %s, %s. වෙන්කිරීම %s: ඔබ ගෙවූ සම්පූර්ණ මුදල වන LKR %s ආපසු ලැබේ.");
    private static final Map<String, String> CAR_LEFT = Map.of(
            "en", "Your shared car has started: %s, car %s, booking %s. Have a good trip.",
            "ta", "உங்கள் பகிர்வு கார் புறப்பட்டுவிட்டது: %s, கார் %s, முன்பதிவு %s. இனிய பயணம்.",
            "si", "ඔබේ හවුල් කාරය පිටත් වුණා: %s, කාරය %s, වෙන්කිරීම %s. සුබ ගමනක්.");
    private static final Map<String, String> CAR_ARRIVED = Map.of(
            "en", "Your trip %s is finished, car %s, booking %s. Thank you for travelling with us.",
            "ta", "உங்கள் பயணம் %s முடிந்தது, கார் %s, முன்பதிவு %s. எங்களுடன் பயணித்ததற்கு நன்றி.",
            "si", "ඔබේ ගමන %s අවසන්, කාරය %s, වෙන්කිරීම %s. අප සමඟ ගමන් කළ ඔබට ස්තුතියි.");
    private static final Map<String, String> SEATS_GIVEN_UP = Map.of(
            "en", "A passenger cancelled: %s, %s, seats %s, booking %s. These seats are on sale again.",
            "ta", "ஒரு பயணி ரத்து செய்துள்ளார்: %s, %s, இருக்கைகள் %s, முன்பதிவு %s. இந்த இருக்கைகள் மீண்டும் விற்பனைக்கு உள்ளன.",
            "si", "මගියෙකු අවලංගු කළා: %s, %s, ආසන %s, වෙන්කිරීම %s. මෙම ආසන නැවත විකිණීමට ඇත.");

    private static final Map<String, String> CASH_TRIP_CANCELLED = Map.of(
            "en", "%s cancelled your trip %s, %s. Booking %s has ended. You pay nothing.",
            "ta", "%s உங்கள் பயணத்தை ரத்து செய்துள்ளது: %s, %s. முன்பதிவு %s முடிந்தது. நீங்கள் எதுவும் செலுத்த வேண்டாம்.",
            "si", "%s ඔබේ ගමන අවලංගු කළා: %s, %s. වෙන්කිරීම %s අවසන්. ඔබ කිසිවක් ගෙවිය යුතු නැත.");

    private static final Map<String, String> CASH_TAKEN = Map.of(
            "en", "%s received LKR %s in cash for booking %s. Receipt %s. Still to pay: LKR %s.",
            "ta", "%s முன்பதிவு %3$s-க்கு LKR %2$s பணமாகப் பெற்றது. ரசீது %4$s. இன்னும் செலுத்த வேண்டியது: LKR %5$s.",
            "si", "%s වෙන්කිරීම %3$s සඳහා LKR %2$s මුදලින් ලැබුණා. රිසිට්පත %4$s. තව ගෙවිය යුතු: LKR %5$s.");

    private static final Map<String, String> MISSED = Map.of(
            "en", "%s recorded that you did not come: %s, %s. Booking %s. If that is wrong, tell the driver or the company now.",
            "ta", "நீங்கள் வரவில்லை என %s பதிவு செய்துள்ளது: %s, %s. முன்பதிவு %s. இது தவறென்றால் ஓட்டுநரிடம் அல்லது நிறுவனத்திடம் உடனே கூறவும்.",
            "si", "ඔබ නොපැමිණි බව %s සටහන් කළා: %s, %s. වෙන්කිරීම %s. මෙය වැරදි නම් රියදුරුට හෝ සමාගමට දැන්ම කියන්න.");

    private static final Map<String, String> CHARGE_ASKED = Map.of(
            "en", "%s asks for LKR %s extra for booking %s. You pay it only if you approve it under My trips.",
            "ta", "முன்பதிவு %3$s க்கு %1$s கூடுதலாக LKR %2$s கேட்கிறது. எனது பயணங்களில் நீங்கள் ஏற்றால் மட்டுமே செலுத்துவீர்கள்.",
            "si", "වෙන්කිරීම %3$s සඳහා %1$s අමතර LKR %2$s ක් ඉල්ලයි. මගේ ගමන් තුළ ඔබ අනුමත කළහොත් පමණක් ගෙවන්න.");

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

    @TransactionalEventListener
    void on(BookingConfirmed event) {
        var seats = event.travellers().stream().map(BookingConfirmed.Traveller::seat).filter(Objects::nonNull).collect(Collectors.joining(", "));
        accounts.find(event.passengerUserId()).ifPresent(user -> send(user.phone(), (seats.isEmpty() ? VAN_BOOKED : BOOKED).get(user.locale()).formatted(
                event.reference(), event.trip().route(user.locale()), DAY_AND_TIME.format(event.pickupAt().atZone(zone)),
                event.trip().registrationNumber(), seats)));
    }

    /** Somebody who chose the other trip sees it in the app at once and gets the usual confirmation. */
    @TransactionalEventListener
    void on(BookingMoved event) {
        var seats = event.travellers().stream().map(BookingConfirmed.Traveller::seat).collect(Collectors.joining(", "));
        var pickup = DAY_AND_TIME.format(event.pickupAt().atZone(zone));
        accounts.find(event.passengerUserId()).ifPresent(user -> send(user.phone(), event.answerBy() == null
                ? BOOKED.get(user.locale()).formatted(event.reference(), event.trip().route(user.locale()), pickup, event.trip().registrationNumber(), seats)
                : MOVED.get(user.locale()).formatted(
                        event.reference(), event.trip().route(user.locale()), event.trip().company(), event.trip().registrationNumber(), pickup, seats,
                        DAY_AND_TIME.format(event.answerBy().atZone(zone)))));
    }

    @TransactionalEventListener
    void on(CarBookingConfirmed event) {
        var pickup = DAY_AND_TIME.format(event.pickupAt().atZone(zone));
        accounts.find(event.passengerUserId()).ifPresent(user -> send(user.phone(), CAR_BOOKED.get(user.locale()).formatted(
                event.reference(), event.route(user.locale()), pickup, event.registrationNumber(), event.seats())));
        accounts.find(event.ownerUserId()).ifPresent(user -> send(user.phone(), SEATS_SOLD.get(user.locale()).formatted(
                event.route(user.locale()), pickup, event.seats(), event.reference())));
    }

    @TransactionalEventListener
    void on(CarBookingCancelled event) {
        var departs = DAY_AND_TIME.format(event.departsAt().atZone(zone));
        if (event.byOwner()) {
            accounts.find(event.passengerUserId()).ifPresent(user -> send(user.phone(), CAR_TRIP_CANCELLED.get(user.locale()).formatted(
                    event.route(user.locale()), departs, event.reference(), money(event.refund()))));
        } else {
            accounts.find(event.ownerUserId()).ifPresent(user -> send(user.phone(), SEATS_GIVEN_UP.get(user.locale()).formatted(
                    event.route(user.locale()), departs, event.seats(), event.reference())));
        }
    }

    @TransactionalEventListener
    void on(CarTripMoved event) {
        accounts.find(event.passengerUserId()).ifPresent(user -> send(user.phone(), (event.arrived() ? CAR_ARRIVED : CAR_LEFT).get(user.locale()).formatted(
                event.route(user.locale()), event.registrationNumber(), event.reference())));
    }

    @TransactionalEventListener
    void on(CarOfferMoved event) {
        var texts = switch (event.move()) {
            case OFFER -> OFFER_NEW;
            case COUNTER -> OFFER_COUNTERED;
            case ACCEPT -> event.toOwner() ? OFFER_ACCEPTED_BY_PASSENGER : OFFER_ACCEPTED;
            case REFUSE -> OFFER_REFUSED;
        };
        accounts.find(event.receiverUserId()).ifPresent(user -> send(user.phone(), texts.get(user.locale()).formatted(
                event.route(user.locale()), DAY_AND_TIME.format(event.departsAt().atZone(zone)), event.seats(), money(event.seatPrice()),
                DAY_AND_TIME.format(event.until().atZone(zone)))));
    }

    @TransactionalEventListener
    void on(ChargeAsked event) {
        accounts.find(event.passengerUserId()).ifPresent(user -> send(user.phone(), CHARGE_ASKED.get(user.locale()).formatted(
                event.company(), money(event.amount()), event.bookingReference())));
    }

    /** Passengers who cancel see the refund in the app. Here the company cancelled, so they do not know yet. */
    @TransactionalEventListener
    void on(BookingCancelled event) {
        if (event.reason() == BookingCancelled.Reason.TRIP_CANCELLED) {
            accounts.find(event.passengerUserId()).ifPresent(user -> send(user.phone(), (event.cash() ? CASH_TRIP_CANCELLED : TRIP_CANCELLED).get(user.locale()).formatted(
                    event.trip().company(), event.trip().route(user.locale()), DAY_AND_TIME.format(event.trip().departsAt().atZone(zone)), event.reference(),
                    money(event.refund()))));
        }
    }

    @TransactionalEventListener
    void on(CashCollected event) {
        accounts.find(event.passengerUserId()).ifPresent(user -> send(user.phone(), CASH_TAKEN.get(user.locale()).formatted(
                event.company(), money(event.amount()), event.bookingReference(), event.receipt(), money(event.outstanding()))));
    }

    @TransactionalEventListener
    void on(BookingMissed event) {
        accounts.find(event.passengerUserId()).ifPresent(user -> send(user.phone(), MISSED.get(user.locale()).formatted(
                event.trip().company(), event.trip().route(user.locale()), DAY_AND_TIME.format(event.trip().departsAt().atZone(zone)), event.reference())));
    }

    private static String money(BigDecimal amount) {
        return new DecimalFormat("#,##0.##", DecimalFormatSymbols.getInstance(Locale.ENGLISH)).format(amount);
    }

    private void send(String phone, String text) {
        try {
            sms.send(phone, text);
        } catch (ApiException e) {
            log.warn("A text message was not sent: {}", e.code());
        }
    }
}
