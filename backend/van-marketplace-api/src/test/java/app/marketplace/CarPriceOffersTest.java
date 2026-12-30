package app.marketplace;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.hamcrest.Matchers.hasSize;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.Callable;
import java.util.concurrent.Executors;
import org.junit.jupiter.api.Test;
import org.springframework.test.util.ReflectionTestUtils;
import org.springframework.test.web.servlet.ResultActions;

/** Passenger and owner agree on a price, and only then the passenger books at it. The owner asks LKR 4,500 for a seat. */
class CarPriceOffersTest extends CarBookingSteps {

    private static final String MADE = "/api/v1/car-sharing/offers";
    private static final String RECEIVED = "/api/v1/car-sharing/owner/offers";

    @Test
    void bothSidesAgreeAndThePassengerBooksAtThatPrice() throws Exception {
        as(passenger, get(SEARCH + "/" + trip)).andExpect(jsonPath("$.lowestOffer").value(3150));
        var id = offered(2, 3500);
        mine(id).andExpect(jsonPath("$.status").value("SENT")).andExpect(jsonPath("$.askedPrice").value(4500)).andExpect(jsonPath("$.total").value(7000))
                .andExpect(jsonPath("$.owner").value("R. Nathan")).andExpect(jsonPath("$.until").exists()).andExpect(jsonPath("$.commissionPercent").doesNotExist())
                .andExpect(jsonPath("$.steps", hasSize(1))).andExpect(jsonPath("$.steps[0].message").value("Small bags only"))
                .andExpect(jsonPath("$.steps[0].byPassenger").value(true));
        assertThat(SENT.get(owner.phone())).contains("Colombo - Jaffna").contains("3,500");
        as(owner, get(RECEIVED)).andExpect(jsonPath("$", hasSize(1))).andExpect(jsonPath("$[0].id").value(id))
                .andExpect(jsonPath("$[0].commissionPercent").value(10)).andExpect(jsonPath("$[0].lowestPrice").value(3150));

        // An offer keeps no seats, and is not a price yet.
        find(3, 3).andExpect(jsonPath("$[0].freeSeats").value(3));
        bookWith(id, 3500, 1, 2).andExpect(jsonPath("$.code").value("OFFER_NOT_AGREED"));

        answer(owner, RECEIVED, id, "counter", 4200).andExpect(status().isOk()).andExpect(jsonPath("$.status").value("COUNTERED"));
        assertThat(SENT.get(passenger.phone())).contains("4,200");
        answer(passenger, MADE, id, "accept", 3500).andExpect(jsonPath("$.code").value("PRICE_CHANGED"));
        answer(passenger, MADE, id, "accept", 4200).andExpect(jsonPath("$.status").value("ACCEPTED")).andExpect(jsonPath("$.mayCounter").value(false));
        assertThat(SENT.get(owner.phone())).contains("4,200");

        bookWith(id, 4500, 1, 2).andExpect(jsonPath("$.code").value("PRICE_CHANGED"));
        bookWith(id, 4200, 1).andExpect(jsonPath("$.code").value("OFFER_SEATS_WRONG"));
        var booking = id(bookWith(id, 4200, 1, 2).andExpect(status().isCreated()).andExpect(jsonPath("$.total").value(8400)));
        bookWith(id, 4200, 1, 3).andExpect(jsonPath("$.code").value("OFFER_BOOKED"));
        as(passenger, post(MADE + "/" + id + "/withdraw")).andExpect(jsonPath("$.code").value("OFFER_BOOKED"));
        finish(passenger, pay(passenger, booking), true).andExpect(jsonPath("$.status").value("SUCCESS"));
        booking(passenger, booking).andExpect(jsonPath("$.status").value("CONFIRMED")).andExpect(jsonPath("$.seatPrice").value(4200));
        mine(id).andExpect(jsonPath("$.bookingId").value(booking)).andExpect(jsonPath("$.steps", hasSize(3)));
        bookWith(id, 4200, 3, 2).andExpect(jsonPath("$.code").value("OFFER_BOOKED"));
        // The next person pays what the owner asks.
        book(person("PASSENGER"), key(), 3).andExpect(jsonPath("$.seatPrice").value(4500));
    }

    @Test
    void theSidesTakeTurnsAndMayNotAnswerForEver() throws Exception {
        var id = offered(1, 3200);
        answer(passenger, MADE, id, "accept", 3200).andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("NOT_YOUR_TURN"));
        answer(owner, RECEIVED, id, "counter", 4400).andExpect(status().isOk());
        answer(owner, RECEIVED, id, "counter", 4300).andExpect(jsonPath("$.code").value("NOT_YOUR_TURN"));
        answer(passenger, MADE, id, "counter", 3400).andExpect(status().isOk());
        answer(owner, RECEIVED, id, "counter", 4200).andExpect(jsonPath("$.mayCounter").value(false));
        answer(passenger, MADE, id, "counter", 3600).andExpect(jsonPath("$.code").value("NO_MORE_COUNTER_OFFERS"));
        as(passenger, post(MADE + "/" + id + "/refuse")).andExpect(jsonPath("$.status").value("REFUSED")).andExpect(jsonPath("$.until").doesNotExist());
        answer(owner, RECEIVED, id, "accept", 4200).andExpect(jsonPath("$.code").value("OFFER_CLOSED"));
    }

    @Test
    void wrongOffersAreRefused() throws Exception {
        offer(passenger, 1, 3149).andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("OFFER_OUT_OF_RANGE"));
        offer(passenger, 1, 4501).andExpect(jsonPath("$.code").value("OFFER_OUT_OF_RANGE"));
        offer(passenger, 4, 4000).andExpect(jsonPath("$.code").value("NOT_ENOUGH_SEATS"));
        offer(owner, 1, 4000).andExpect(jsonPath("$.code").value("OWN_TRIP"));
        offered(1, 4000);
        offer(passenger, 1, 4100).andExpect(jsonPath("$.code").value("OFFER_EXISTS"));
        price(4500, false);
        offer(person("PASSENGER"), 1, 4000).andExpect(jsonPath("$.code").value("NEGOTIATION_CLOSED"));
        as(passenger, get(SEARCH + "/" + trip)).andExpect(jsonPath("$.lowestOffer").doesNotExist()).andExpect(jsonPath("$.offer.negotiable").value(false));
        price(4500, true);
        open(false);
        offer(person("PASSENGER"), 1, 4000).andExpect(jsonPath("$.code").value("CAR_SHARING_CLOSED"));
        open(true);
        mvc.perform(get(MADE)).andExpect(status().isUnauthorized());
    }

    @Test
    void nobodyCanSendOffersForEver() throws Exception {
        for (int i = 0; i < 3; i++) {
            as(owner, post(RECEIVED + "/" + offered(1, 3500 + i) + "/refuse")).andExpect(status().isOk());
        }
        offer(passenger, 1, 4000).andExpect(jsonPath("$.code").value("TOO_MANY_OFFERS"));
        book(passenger, key(), 1).andExpect(status().isCreated());
    }

    @Test
    void anOfferBelongsToTwoPeopleOnly() throws Exception {
        var id = offered(1, 4000);
        var stranger = person("PASSENGER");
        as(stranger, get(MADE + "/" + id)).andExpect(status().isNotFound());
        answer(stranger, MADE, id, "accept", 4000).andExpect(status().isNotFound());
        as(stranger, post(MADE + "/" + id + "/withdraw")).andExpect(status().isNotFound());
        as(passenger, get(RECEIVED + "/" + id)).andExpect(status().is4xxClientError());
        // The passenger cannot answer in the place of the owner.
        answer(passenger, RECEIVED, id, "accept", 4000).andExpect(status().is4xxClientError());
        as(owner, get(MADE + "/" + id)).andExpect(status().isNotFound());
        answer(owner, RECEIVED, id, "accept", 4000).andExpect(jsonPath("$.status").value("ACCEPTED"));
        send(stranger, key(), withOffer(id, 4000, 1)).andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("OFFER_NOT_FOUND"));
    }

    @Test
    void anOfferEndsWhenTheTimeIsOver() throws Exception {
        var id = offered(1, 4000);
        runOutOffer(id);
        mine(id).andExpect(jsonPath("$.status").value("EXPIRED"));
        answer(owner, RECEIVED, id, "accept", 4000).andExpect(jsonPath("$.code").value("OFFER_EXPIRED"));
        // A new one is possible at once, and closes the old one.
        var second = offered(1, 4100);
        mine(id).andExpect(jsonPath("$.steps", hasSize(2))).andExpect(jsonPath("$.steps[1].action").value("EXPIRE"));
        answer(owner, RECEIVED, second, "accept", 4100).andExpect(status().isOk());
        runOutOffer(second);
        bookWith(second, 4100, 1).andExpect(jsonPath("$.code").value("OFFER_NOT_AGREED"));
        cleanUp();
        assertThat(state(second)).isEqualTo("EXPIRED");
    }

    @Test
    void anAgreedPriceStaysAfterAMissedPaymentButIsUsedOnce() throws Exception {
        var id = agreed(1, 4000);
        var late = id(bookWith(id, 4000, 1).andExpect(status().isCreated()));
        var payment = pay(passenger, late);
        runOut(late);
        cleanUp();
        assertThat(state(id)).isEqualTo("ACCEPTED");
        var again = id(bookWith(id, 4000, 2).andExpect(status().isCreated()));
        booking(passenger, late).andExpect(jsonPath("$.status").value("EXPIRED"));
        // The first payment arrives after all. The agreed price was for one booking only, so the money goes back.
        finish(passenger, payment, true).andExpect(jsonPath("$.status").value("REFUND_PENDING"));
        finish(passenger, pay(passenger, again), true).andExpect(jsonPath("$.status").value("SUCCESS"));
        booking(passenger, again).andExpect(jsonPath("$.status").value("CONFIRMED"));
        runOutOffer(id);
        cleanUp();
        assertThat(state(id)).isEqualTo("ACCEPTED");
    }

    @Test
    void aChangedPriceOfTheTripDoesNotChangeWhatIsAgreed() throws Exception {
        var id = agreed(1, 4000);
        price(5000, false);
        bookWith(id, 4000, 1).andExpect(status().isCreated()).andExpect(jsonPath("$.seatPrice").value(4000));
    }

    @Test
    void aTripWithOffersStaysOnSaleAndCancellingItEndsThem() throws Exception {
        var id = agreed(1, 4000);
        as(owner, post(MINE + "/" + trip + "/unpublish")).andExpect(jsonPath("$.code").value("TRIP_HAS_BOOKINGS"));
        as(owner, post(MINE + "/" + trip + "/cancel")).andExpect(status().isOk());
        assertThat(state(id)).isEqualTo("EXPIRED");
        bookWith(id, 4000, 1).andExpect(status().isNotFound());
    }

    @Test
    void aWithdrawnOfferIsOver() throws Exception {
        var id = agreed(1, 4000);
        as(passenger, post(MADE + "/" + id + "/withdraw")).andExpect(jsonPath("$.status").value("WITHDRAWN"));
        bookWith(id, 4000, 1).andExpect(jsonPath("$.code").value("OFFER_NOT_AGREED"));
        as(passenger, post(MADE + "/" + id + "/withdraw")).andExpect(jsonPath("$.code").value("OFFER_CLOSED"));
    }

    @Test
    void onlyOneOfManyAnswersCounts() throws Exception {
        var id = offered(1, 4000);
        try (var pool = Executors.newFixedThreadPool(8)) {
            var tasks = new ArrayList<Callable<Integer>>();
            for (int i = 0; i < 8; i++) {
                var action = i % 2 == 0 ? "accept" : "counter";
                tasks.add(() -> answer(owner, RECEIVED, id, action, action.equals("accept") ? 4000 : 4300).andReturn().getResponse().getStatus());
            }
            var codes = new ArrayList<Integer>();
            for (var answer : pool.invokeAll(tasks)) {
                codes.add(answer.get());
            }
            assertThat(codes).containsOnly(200, 409).containsOnlyOnce(200);
        }
        mine(id).andExpect(jsonPath("$.steps", hasSize(2)));
    }

    @Test
    void theRecordOfTheTalksCannotBeChanged() throws Exception {
        var id = offered(1, 4000);
        for (var change : List.of(
                "UPDATE cs_offer_steps SET seat_price = 1 WHERE offer_id = ?::uuid", "DELETE FROM cs_offer_steps WHERE offer_id = ?::uuid",
                "UPDATE cs_offers SET seat_price = 1 WHERE id = ?::uuid", "UPDATE cs_offers SET status = 'ACCEPTED' WHERE id = ?::uuid")) {
            assertThatThrownBy(() -> jdbc.sql(change).param(id).update()).as(change).isInstanceOf(org.springframework.dao.DataAccessException.class);
        }
    }

    // ---- steps

    private ResultActions offer(Person person, int seats, int price) throws Exception {
        return as(person, post(SEARCH + "/" + trip + "/offers").content(
                "{\"seats\": %d, \"seatPrice\": %d, \"message\": \" Small bags only \"}".formatted(seats, price)));
    }

    private String offered(int seats, int price) throws Exception {
        return id(offer(passenger, seats, price).andExpect(status().isCreated()));
    }

    private String agreed(int seats, int price) throws Exception {
        var id = offered(seats, price);
        answer(owner, RECEIVED, id, "accept", price).andExpect(status().isOk());
        return id;
    }

    private ResultActions answer(Person person, String side, String id, String action, int price) throws Exception {
        return as(person, post(side + "/" + id + "/" + action).content("{\"seatPrice\": " + price + "}"));
    }

    private ResultActions mine(String id) throws Exception {
        return as(passenger, get(MADE + "/" + id)).andExpect(status().isOk());
    }

    private String withOffer(String offer, int price, int... seats) {
        return input(price, seats).replaceFirst("\\{", "{\"offerId\": \"" + offer + "\", ");
    }

    private ResultActions bookWith(String offer, int price, int... seats) throws Exception {
        return send(passenger, key(), withOffer(offer, price, seats));
    }

    private void price(int price, boolean negotiable) throws Exception {
        as(owner, put(MINE + "/" + trip + "/price").content("{\"seatPrice\": %d, \"negotiable\": %s}".formatted(price, negotiable))).andExpect(status().isOk());
    }

    private String state(String id) {
        return jdbc.sql("SELECT status FROM cs_offers WHERE id = ?::uuid").param(id).query(String.class).single();
    }

    private void cleanUp() {
        ReflectionTestUtils.invokeMethod(context.getBean("carBookings"), "expire");
        ReflectionTestUtils.invokeMethod(context.getBean("carPriceOffers"), "expire");
    }

    /** Offers change only through their steps, so their guard sleeps for a moment. */
    private void runOutOffer(String id) {
        jdbc.sql("ALTER TABLE cs_offers DISABLE TRIGGER cs_offer_protected").update();
        jdbc.sql("UPDATE cs_offers SET valid_until = now() - interval '1 second' WHERE id = ?::uuid").param(id).update();
        jdbc.sql("ALTER TABLE cs_offers ENABLE TRIGGER cs_offer_protected").update();
    }
}
