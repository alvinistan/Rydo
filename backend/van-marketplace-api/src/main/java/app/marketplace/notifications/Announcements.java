package app.marketplace.notifications;

import static app.marketplace.notifications.NotificationDto.Audience.CAR_OWNER;
import static app.marketplace.notifications.NotificationDto.Audience.COMPANY;
import static app.marketplace.notifications.NotificationDto.Audience.DRIVER;
import static app.marketplace.notifications.NotificationDto.Audience.PASSENGER;

import app.marketplace.bookings.BookingCancelled;
import app.marketplace.bookings.BookingConfirmed;
import app.marketplace.bookings.BookingMissed;
import app.marketplace.bookings.BookingMoved;
import app.marketplace.bookings.BookingNews;
import app.marketplace.bookings.MoveToPay;
import app.marketplace.bookings.TicketHeld;
import app.marketplace.carsharing.CarBookingCancelled;
import app.marketplace.carsharing.CarBookingConfirmed;
import app.marketplace.carsharing.CarComplaintDecided;
import app.marketplace.carsharing.CarMessageSent;
import app.marketplace.carsharing.CarPersonTold;
import app.marketplace.carsharing.CarPlaceMoved;
import app.marketplace.carsharing.CarReviewed;
import app.marketplace.carsharing.CarTripMoved;
import app.marketplace.carsharing.CarTripWithdrawn;
import app.marketplace.common.CheckOutcome;
import app.marketplace.common.config.MarketplaceProperties;
import app.marketplace.common.files.PaperEnding;
import app.marketplace.drivers.DriverChecked;
import app.marketplace.drivers.DriverInvited;
import app.marketplace.notifications.NotificationDto.Audience;
import app.marketplace.notifications.NotificationDto.Link;
import app.marketplace.owners.BankAccountSent;
import app.marketplace.owners.OwnerChecked;
import app.marketplace.owners.Owners;
import app.marketplace.payments.CashCollected;
import app.marketplace.payments.CashCorrected;
import app.marketplace.privatehire.ChargeAnswered;
import app.marketplace.privatehire.ChargeAsked;
import app.marketplace.privatehire.HireAsked;
import app.marketplace.privatehire.HirePriced;
import app.marketplace.refunds.ComplaintRefunded;
import app.marketplace.refunds.RefundPaid;
import app.marketplace.releases.PassengerDetailsReleased;
import app.marketplace.releases.PassengerReleases;
import app.marketplace.settlements.PayoutHeld;
import app.marketplace.settlements.PayoutPaid;
import app.marketplace.support.CompanyAsked;
import app.marketplace.support.DriverNeedsHelp;
import app.marketplace.support.EmergencyWaits;
import app.marketplace.support.FamilyAlarmed;
import app.marketplace.support.HelpAnswered;
import app.marketplace.trips.TripDriverChanged;
import app.marketplace.reviews.TripReviewed;
import app.marketplace.trips.FewBookings;
import app.marketplace.trips.TripSales;
import app.marketplace.users.Accounts;
import app.marketplace.vehicleverification.VehicleChecked;
import java.math.BigDecimal;
import java.text.DecimalFormat;
import java.text.DecimalFormatSymbols;
import java.time.Instant;
import java.time.ZoneId;
import java.time.format.DateTimeFormatter;
import java.util.List;
import java.util.Locale;
import java.util.Objects;
import java.util.UUID;
import java.util.function.Function;
import java.util.stream.Collectors;
import org.springframework.context.event.EventListener;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

/** Who is told what. Everything appears in the apps. What people must know without opening the app also goes out as a text message. */
@Component
@Transactional(propagation = Propagation.MANDATORY)
class Announcements {

    private static final DateTimeFormatter DAY_AND_TIME = DateTimeFormatter.ofPattern("dd/MM HH:mm");
    private static final DateTimeFormatter DAY = DateTimeFormatter.ofPattern("dd/MM/yyyy");

    private final Inbox inbox;
    private final CompanyAlerts wishes;
    private final Texts texts;
    private final Accounts accounts;
    private final Owners owners;
    private final ZoneId zone;

    Announcements(Inbox inbox, CompanyAlerts wishes, Texts texts, Accounts accounts, Owners owners, MarketplaceProperties properties) {
        this.inbox = inbox;
        this.wishes = wishes;
        this.texts = texts;
        this.accounts = accounts;
        this.owners = owners;
        this.zone = properties.timeZone();
    }

    // ---- drivers

    /** The driver may have no account yet, so the message is in the language of the company. The driver app shows the invitation itself. */
    @EventListener
    void on(DriverInvited event) {
        accounts.find(event.invitedBy()).ifPresent(owner -> inbox.sms(
                event.phone(), texts.of("INVITATION", language -> new Object[] {event.company()}).get(owner.locale()).text()));
    }

    @EventListener
    void on(TripDriverChanged event) {
        var code = (event.trips() == 1 ? "TRIP_" : "TRIPS_") + (event.assigned() ? "GIVEN" : "TAKEN");
        person(event.driverUserId(), DRIVER, code, event.assigned() ? Link.DRIVER_TRIP : null, event.assigned() ? event.firstTripId() : null, true,
                language -> new Object[] {event.route(language), at(event.departsAt()), event.vehicle(), event.trips()});
    }

    // ---- passengers and the companies that they travel with

    @EventListener
    void on(BookingConfirmed event) {
        var seats = seats(event.travellers());
        person(event.passengerUserId(), PASSENGER, seats.isEmpty() ? "VAN_BOOKED" : "BOOKED", Link.BOOKING, event.bookingId(), true, language -> new Object[] {
            event.reference(), event.trip().route(language), at(event.pickupAt()), event.trip().registrationNumber(), seats});
        company(event.trip(), seats.isEmpty() ? "VAN_HIRED" : "SEATS_BOOKED", seats);
    }

    /** Somebody who chose the other trip sees it in the app at once and gets the usual confirmation. */
    @EventListener
    void on(BookingMoved event) {
        var seats = seats(event.travellers());
        if (event.answerBy() == null) {
            person(event.passengerUserId(), PASSENGER, "BOOKED", Link.BOOKING, event.bookingId(), true, language -> new Object[] {
                event.reference(), event.trip().route(language), at(event.pickupAt()), event.trip().registrationNumber(), seats});
        } else {
            person(event.passengerUserId(), PASSENGER, "MOVED", Link.BOOKING, event.bookingId(), true, language -> new Object[] {
                event.reference(), event.trip().route(language), event.trip().company(), event.trip().registrationNumber(), at(event.pickupAt()), seats,
                at(event.answerBy())});
        }
        company(event.trip(), "PASSENGERS_JOINED", seats);
    }

    private void company(TripSales.Summary trip, String code, String seats) {
        owner(trip.ownerId(), code, Link.TRIP, trip.id(), false, language -> new Object[] {trip.route(language), at(trip.departsAt()), seats});
    }

    /** Passengers who cancel see the refund in the app. When the company cancels they do not know yet, and the other way round. */
    @EventListener
    void on(BookingCancelled event) {
        var trip = event.trip();
        if (event.reason() == BookingCancelled.Reason.TRIP_CANCELLED) {
            person(event.passengerUserId(), PASSENGER, event.cash() ? "CASH_TRIP_CANCELLED" : "TRIP_CANCELLED", Link.BOOKING, event.bookingId(), true,
                    language -> new Object[] {trip.company(), trip.route(language), at(trip.departsAt()), event.reference(), money(event.refund())});
        } else {
            owner(trip.ownerId(), "BOOKING_GIVEN_UP", Link.TRIP, trip.id(), false,
                    language -> new Object[] {trip.route(language), at(trip.departsAt())});
        }
        if (event.reason() == BookingCancelled.Reason.TEAM_CANCELLED) {
            person(event.passengerUserId(), PASSENGER, "CANCELLED_BY_US", Link.BOOKING, event.bookingId(), true,
                    language -> new Object[] {event.reference(), trip.route(language), at(trip.departsAt()), money(event.refund())});
        }
    }

    @EventListener
    void on(TicketHeld event) {
        person(event.passengerUserId(), PASSENGER, "TICKET_HELD", Link.BOOKING, event.bookingId(), true, language -> new Object[] {
            event.trip().route(language), event.token(), money(event.value()), DAY.format(event.validUntil().atZone(zone))});
    }

    @EventListener
    void on(MoveToPay event) {
        person(event.passengerUserId(), PASSENGER, "MOVE_TO_PAY", Link.BOOKING, event.bookingId(), true, language -> new Object[] {
            event.trip().route(language), at(event.trip().departsAt()), money(event.rest()), at(event.until())});
    }

    @EventListener
    void on(BookingNews event) {
        var trip = event.trip();
        switch (event.kind()) {
            case STARTED -> {
                // A trip that is recorded only afterwards is no news.
                if (Instant.now().isBefore(trip.arrivesAt())) {
                    person(event.passengerUserId(), PASSENGER, "TRIP_STARTED", Link.BOOKING, event.bookingId(), false,
                            language -> new Object[] {trip.route(language), trip.registrationNumber(), event.reference()});
                }
            }
            case DRIVER_REPLACED -> person(event.passengerUserId(), PASSENGER, "DRIVER_CHANGED", Link.BOOKING, event.bookingId(), true, language -> new Object[] {
                trip.route(language), at(trip.departsAt()), trip.registrationNumber(), trip.driver(), event.reference()});
            case REMINDER -> person(event.passengerUserId(), PASSENGER, "REMINDER", Link.BOOKING, event.bookingId(), true, language -> new Object[] {
                trip.route(language), event.pickup().name(language), at(event.pickup().at()), trip.registrationNumber(), event.reference()});
        }
    }

    @EventListener
    void on(BookingMissed event) {
        person(event.passengerUserId(), PASSENGER, "MISSED", Link.BOOKING, event.bookingId(), true, language -> new Object[] {
            event.trip().company(), event.trip().route(language), at(event.trip().departsAt()), event.reference()});
    }

    // ---- hiring a van

    @EventListener
    void on(HireAsked event) {
        event.ownerUserIds().stream().filter(user -> wishes.wants(user, "HIRE_REQUEST")).forEach(user -> person(user, COMPANY, "HIRE_REQUEST", Link.HIRE_LEADS, event.requestId(), false, language -> new Object[] {
            TripDriverChanged.route(event.from(), event.to(), language), at(event.departsAt()), event.passengers(), at(event.answerBy())}));
    }

    @EventListener
    void on(HirePriced event) {
        person(event.passengerUserId(), PASSENGER, "HIRE_PRICE", Link.HIRE_REQUEST, event.requestId(), true, language -> new Object[] {
            event.company(), money(event.price()), TripDriverChanged.route(event.from(), event.to(), language), at(event.departsAt()), at(event.chooseBy())});
    }

    @EventListener
    void on(ChargeAsked event) {
        person(event.passengerUserId(), PASSENGER, "CHARGE_ASKED", Link.BOOKING, event.bookingId(), true,
                language -> new Object[] {event.company(), money(event.amount()), event.bookingReference()});
    }

    @EventListener
    void on(ChargeAnswered event) {
        var code = event.agreed() ? "CHARGE_APPROVED" : "CHARGE_REFUSED";
        Function<String, Object[]> values = language -> new Object[] {money(event.amount()), event.bookingReference()};
        owner(event.ownerId(), code, Link.TRIP, event.tripId(), false, values);
        if (event.driverUserId() != null) {
            person(event.driverUserId(), DRIVER, code, Link.DRIVER_TRIP, event.tripId(), false, values);
        }
    }

    // ---- money

    @EventListener
    void on(CashCollected event) {
        person(event.passengerUserId(), PASSENGER, "CASH_TAKEN", Link.BOOKING, event.bookingId(), true, language -> new Object[] {
            event.company(), money(event.amount()), event.bookingReference(), event.receipt(), money(event.outstanding())});
    }

    @EventListener
    void on(CashCorrected event) {
        person(event.passengerUserId(), PASSENGER, "CASH_CORRECTED", Link.BOOKING, event.bookingId(), true, language -> new Object[] {
            event.company(), event.receipt(), money(event.amount()), event.bookingReference(), money(event.outstanding())});
    }

    @EventListener
    void on(RefundPaid event) {
        person(event.passengerUserId(), PASSENGER, "REFUND_BACK", event.bookingId() == null ? Link.CAR_BOOKINGS : Link.BOOKING, event.bookingId(), false,
                language -> new Object[] {money(event.amount()), event.reference()});
    }

    /** Both sides learn what was decided. */
    @EventListener
    void on(ComplaintRefunded event) {
        person(event.passengerUserId(), PASSENGER, "COMPLAINT_REFUND", Link.BOOKING, event.bookingId(), false,
                language -> new Object[] {money(event.amount()), event.reference()});
        owner(event.trip().ownerId(), event.byCompany() ? "COMPLAINT_YOU_PAY" : "COMPLAINT_WE_PAY", Link.TRIP, event.trip().id(), false,
                language -> new Object[] {event.reference(), event.trip().route(language), at(event.trip().departsAt()), money(event.amount())});
    }

    @EventListener
    void on(PayoutPaid event) {
        Function<String, Object[]> values = language -> new Object[] {money(event.amount()), event.account()};
        if (event.carSharing()) {
            owners.find(event.ownerId()).ifPresent(owner -> person(owner.userId(), CAR_OWNER, "PAYOUT_PAID", Link.EARNINGS, null, false, values));
        } else {
            owner(event.ownerId(), "PAYOUT_PAID", Link.EARNINGS, null, false, values);
        }
    }

    /** The owner is not told the reason, because it may lead to the person who reported something. */
    @EventListener
    void on(PayoutHeld event) {
        owners.find(event.ownerId()).ifPresent(owner -> person(
                owner.userId(), CAR_OWNER, event.released() ? "PAYOUT_GOES_ON" : "PAYOUT_ON_HOLD", Link.EARNINGS, null, false, language -> new Object[] {}));
    }

    // ---- papers

    @EventListener
    void on(BankAccountSent event) {
        owners.ofUser(event.userId()).ifPresent(owner -> owner(owner.id(), "BANK_ACCOUNT", Link.BANK_ACCOUNT, null, true, language -> new Object[] {event.lastDigits()}));
    }

    @EventListener
    void on(OwnerChecked event) {
        var bank = event.account() != null;
        owner(event.ownerId(), code(event.outcome()), bank ? Link.BANK_ACCOUNT : Link.COMPANY, null, false, language -> new Object[] {
            bank ? texts.word(language, "SUBJECT_BANK", event.account()) : texts.word(language, "SUBJECT_COMPANY"), event.message()});
    }

    @EventListener
    void on(DriverChecked event) {
        owner(event.ownerId(), code(event.outcome()), Link.DRIVER, event.driverId(), false,
                language -> new Object[] {texts.word(language, "SUBJECT_DRIVER", event.name()), event.message()});
        if (event.userId() != null) {
            person(event.userId(), DRIVER, code(event.outcome()), Link.DRIVER_PAPERS, null, false,
                    language -> new Object[] {texts.word(language, "SUBJECT_OWN_PAPERS"), event.message()});
        }
    }

    @EventListener
    void on(VehicleChecked event) {
        owner(event.ownerId(), code(event.outcome()), Link.VEHICLE, event.vehicleId(), false,
                language -> new Object[] {texts.word(language, "SUBJECT_VEHICLE", event.registrationNumber()), event.message()});
    }

    @EventListener
    void on(PaperEnding event) {
        var driver = event.of() == PaperEnding.Of.DRIVER;
        owner(event.ownerId(), "PAPER_ENDING", driver ? Link.DRIVER : Link.VEHICLE, event.parentId(), event.once(), false, language -> new Object[] {
            texts.word(language, driver ? "SUBJECT_DRIVER" : "SUBJECT_VEHICLE", event.name()), DAY.format(event.on())});
    }

    // ---- what a company can do better

    @EventListener
    void on(FewBookings event) {
        var trip = event.trip();
        owner(trip.ownerId(), "FEW_BOOKINGS", Link.TRIP, trip.id(), "few:" + trip.id(), false,
                language -> new Object[] {trip.route(language), at(trip.departsAt()), event.booked(), event.seats()});
    }

    @EventListener
    void on(TripReviewed event) {
        var trip = event.trip();
        owner(trip.ownerId(), "REVIEW_WRITTEN", Link.REVIEWS, null, false, language -> new Object[] {event.rating(), trip.route(language), at(trip.departsAt())});
    }

    private static String code(CheckOutcome outcome) {
        return "CHECK_" + outcome;
    }

    // ---- help

    @EventListener
    void on(HelpAnswered event) {
        person(event.userId(), Audience.valueOf(event.side().name()), "HELP_ANSWERED", Link.HELP, event.ticketId(), false, language -> new Object[] {event.reference(), event.text()});
    }

    @EventListener
    void on(CompanyAsked event) {
        owner(event.ownerId(), "COMPANY_ASKED", Link.HELP, event.ticketId(), false, language -> new Object[] {event.bookingReference(), event.text()});
    }

    @EventListener
    void on(DriverNeedsHelp event) {
        var urgent = event.topic() == DriverNeedsHelp.Topic.EMERGENCY;
        var trip = event.trip();
        owner(trip.ownerId(), urgent ? "DRIVER_EMERGENCY" : "DRIVER_PROBLEM", Link.TRIP, trip.id(), true, language -> new Object[] {
            trip.route(language), at(trip.departsAt()), trip.registrationNumber(), trip.driver(), texts.word(language, "PROBLEM_" + event.topic()),
            event.text() == null ? "" : " " + event.text()});
    }

    /** To somebody without an account, so only as a text message. */
    @EventListener
    void on(FamilyAlarmed event) {
        var name = event.traveller() == null || event.traveller().isBlank() ? event.travellerPhone() : event.traveller();
        var code = event.link() == null ? "FAMILY_ALARM" : "FAMILY_ALARM_LINK";
        inbox.sms(event.phone(), texts.of(code, language -> new Object[] {
            name, event.ride().route(language), event.ride().registrationNumber(), event.travellerPhone(), event.link()}).get(event.locale()).text());
    }

    /** Nothing about the person, and nothing in an inbox: the admin website rings by itself. */
    @EventListener
    void on(EmergencyWaits event) {
        inbox.sms(event.phone(), texts.of("TEAM_ALARM", language -> new Object[] {event.reference()}).get(event.locale()).text());
    }

    // ---- shared cars

    @EventListener
    void on(CarBookingConfirmed event) {
        person(event.passengerUserId(), PASSENGER, "CAR_BOOKED", Link.CAR_BOOKINGS, null, true, language -> new Object[] {
            event.reference(), event.route(language), at(event.pickupAt()), event.registrationNumber(), event.seats()});
        person(event.ownerUserId(), CAR_OWNER, "SEATS_SOLD", Link.CAR_TRIPS, null, true,
                language -> new Object[] {event.route(language), at(event.departsAt()), event.seats()});
    }

    /** It says that there is something to see, and not who travels. */
    @EventListener
    void on(PassengerDetailsReleased event) {
        Function<String, Object[]> values = language -> new Object[] {TripDriverChanged.route(event.from(), event.to(), language), at(event.departsAt())};
        boolean car = event.service() == PassengerReleases.Service.CAR_SHARING;
        person(event.ownerUserId(), car ? CAR_OWNER : COMPANY, "PASSENGERS_RELEASED", car ? Link.CAR_TRIPS : Link.TRIP, car ? null : event.tripId(), false, values);
        event.driverUserIds().forEach(user -> person(user, DRIVER, "PASSENGERS_RELEASED", Link.DRIVER_TRIP, event.tripId(), false, values));
    }

    @EventListener
    void on(CarBookingCancelled event) {
        if (event.by() == CarBookingCancelled.By.TEAM_ONE_BOOKING) {
            person(event.passengerUserId(), PASSENGER, "CAR_BOOKING_CANCELLED_BY_US", Link.CAR_BOOKINGS, null, true,
                    language -> new Object[] {event.reference(), event.route(language), at(event.departsAt()), money(event.refund())});
            person(event.ownerUserId(), CAR_OWNER, "OWN_CAR_BOOKING_CANCELLED", Link.CAR_TRIPS, null, true,
                    language -> new Object[] {event.route(language), at(event.departsAt()), event.seats()});
        } else if (event.by() != CarBookingCancelled.By.PASSENGER) {
            var code = event.by() == CarBookingCancelled.By.TEAM ? "CAR_TRIP_CANCELLED_BY_US" : "CAR_TRIP_CANCELLED";
            person(event.passengerUserId(), PASSENGER, code, Link.CAR_BOOKINGS, null, true,
                    language -> new Object[] {event.route(language), at(event.departsAt()), event.reference(), money(event.refund())});
        } else {
            person(event.ownerUserId(), CAR_OWNER, "SEATS_GIVEN_UP", Link.CAR_TRIPS, null, true,
                    language -> new Object[] {event.route(language), at(event.departsAt()), event.seats()});
        }
    }

    @EventListener
    void on(CarComplaintDecided event) {
        person(event.passengerUserId(), PASSENGER, "COMPLAINT_REFUND", Link.CAR_BOOKINGS, null, false,
                language -> new Object[] {money(event.amount()), event.reference()});
        person(event.ownerUserId(), CAR_OWNER, event.byOwner() ? "COMPLAINT_YOU_PAY" : "COMPLAINT_WE_PAY", Link.CAR_TRIPS, null, false,
                language -> new Object[] {event.reference(), event.route(language), at(event.departsAt()), money(event.amount())});
    }

    @EventListener
    void on(CarPersonTold event) {
        person(event.userId(), event.asOwner() ? CAR_OWNER : PASSENGER, "CAR_PERSON_" + event.what(), event.asOwner() ? Link.CAR_TRIPS : Link.CAR_BOOKINGS, null, false,
                language -> event.text() == null ? new Object[] {} : new Object[] {event.text()});
    }

    @EventListener
    void on(CarTripMoved event) {
        person(event.passengerUserId(), PASSENGER, event.arrived() ? "CAR_ARRIVED" : "CAR_LEFT", Link.CAR_BOOKINGS, null, true,
                language -> new Object[] {event.route(language), event.registrationNumber(), event.reference()});
    }

    @EventListener
    void on(CarTripWithdrawn event) {
        person(event.ownerUserId(), CAR_OWNER, "OWN_CAR_TRIP_" + event.decision(), Link.CAR_TRIPS, null, true,
                language -> new Object[] {event.route(language), at(event.departsAt()), event.reason()});
    }

    @EventListener
    void on(CarMessageSent event) {
        person(event.receiverUserId(), event.toOwner() ? CAR_OWNER : PASSENGER, event.toOwner() ? "CAR_MESSAGE_OWNER" : "CAR_MESSAGE", Link.CAR_MESSAGES, event.bookingId(), false,
                language -> event.toOwner() ? new Object[] {} : new Object[] {event.from(), event.text()});
    }

    @EventListener
    void on(CarPlaceMoved event) {
        boolean toOwner = event.accepted() == null;
        var code = toOwner ? "CAR_PLACE_ASKED" : event.accepted() ? "CAR_PLACE_ADDED" : "CAR_PLACE_REFUSED";
        person(event.receiverUserId(), toOwner ? CAR_OWNER : PASSENGER, code, Link.CAR_TRIP, event.tripId(), false,
                language -> new Object[] {event.route(language), event.place(language), event.extraKm(), event.extraMinutes()});
    }

    @EventListener
    void on(CarReviewed event) {
        var code = event.answer() ? "REVIEWS_OPEN" : event.toOwner() ? "RATED_BY_PASSENGER" : "RATED_BY_OWNER";
        person(event.receiverUserId(), event.toOwner() ? CAR_OWNER : PASSENGER, code, event.toOwner() ? Link.CAR_REVIEWS : Link.CAR_BOOKINGS, null, false,
                language -> new Object[] {event.route(language)});
    }

    // ----

    private void person(UUID userId, Audience audience, String code, Link link, UUID linkId, boolean sms, Function<String, Object[]> values) {
        inbox.tell(userId, audience, code, texts.of(code, values), link, linkId, null, sms);
    }

    private void owner(UUID ownerId, String code, Link link, UUID linkId, boolean sms, Function<String, Object[]> values) {
        owner(ownerId, code, link, linkId, null, sms, values);
    }

    /** Somebody who only shares a private car reads it where the shared cars are. */
    private void owner(UUID ownerId, String code, Link link, UUID linkId, String once, boolean sms, Function<String, Object[]> values) {
        owners.find(ownerId).filter(owner -> owner.carSharingOnly() || wishes.wants(owner.userId(), code)).ifPresent(owner -> inbox.tell(
                owner.userId(), owner.carSharingOnly() ? CAR_OWNER : COMPANY, code, texts.of(code, values), owner.carSharingOnly() ? Link.CAR_REGISTRATION : link,
                owner.carSharingOnly() ? null : linkId, once, sms));
    }

    private static String seats(List<BookingConfirmed.Traveller> travellers) {
        return travellers.stream().map(BookingConfirmed.Traveller::seat).filter(Objects::nonNull).collect(Collectors.joining(", "));
    }

    private String at(Instant time) {
        return DAY_AND_TIME.format(time.atZone(zone));
    }

    private static String money(BigDecimal amount) {
        return new DecimalFormat("#,##0.##", DecimalFormatSymbols.getInstance(Locale.ENGLISH)).format(amount);
    }
}
