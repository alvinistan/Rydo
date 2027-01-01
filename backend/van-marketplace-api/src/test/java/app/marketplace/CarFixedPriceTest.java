package app.marketplace;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.hamcrest.Matchers.hasItem;
import static org.hamcrest.Matchers.not;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.dao.DataAccessException;
import org.springframework.test.web.servlet.ResultMatcher;
import org.springframework.web.servlet.mvc.method.annotation.RequestMappingHandlerMapping;

/** The owner sets the price of a seat, and passengers book at it or not at all. Nobody can bargain, also not with the old addresses. */
class CarFixedPriceTest extends CarBookingSteps {

    private static final String OFFER = "{\"seats\": 1, \"seatPrice\": 2000, \"message\": \"Please\"}";

    /** An address that the server does not know is refused for most people and not found for some. */
    private static final ResultMatcher GONE = result -> assertThat(result.getResponse().getStatus()).isIn(403, 404);

    @Autowired
    @Qualifier("requestMappingHandlerMapping")
    RequestMappingHandlerMapping mappings;

    @Test
    void severalSeatsCostThePublishedPriceTimesTheSeats() throws Exception {
        as(owner, put(MINE + "/" + trip + "/price").content("{\"seatPrice\": 2500}")).andExpect(status().isOk());
        var id = id(send(passenger, key(), input(2500, 1, 2)).andExpect(status().isCreated()).andExpect(jsonPath("$.seatPrice").value(2500))
                .andExpect(jsonPath("$.total").value(5000)).andExpect(jsonPath("$.status").value("PENDING_PAYMENT")));
        finish(passenger, pay(passenger, id), true).andExpect(jsonPath("$.status").value("SUCCESS"));
        booking(passenger, id).andExpect(jsonPath("$.status").value("CONFIRMED")).andExpect(jsonPath("$.total").value(5000));

        // 10% of 2,500 is 250 for each seat.
        var line = jdbc.sql("SELECT customer_amount, commission_amount, owner_amount FROM cs_money_lines WHERE booking_id = ?::uuid").param(id).query().singleRow();
        assertThat(line.values().stream().map(Object::toString)).containsExactly("5000.00", "500.00", "4500.00");

        // A new price is for new bookings only.
        as(owner, put(MINE + "/" + trip + "/price").content("{\"seatPrice\": 2600}")).andExpect(status().isOk());
        booking(passenger, id).andExpect(jsonPath("$.seatPrice").value(2500)).andExpect(jsonPath("$.total").value(5000));
    }

    @Test
    void nobodyBooksAtAnotherPrice() throws Exception {
        for (var price : List.of(1, 4499, 4501)) {
            send(passenger, key(), input(price, 1)).andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("PRICE_CHANGED"));
        }
        // What an old app or a made-up request adds has no effect.
        var extras = "{\"offerId\": \"%s\", \"total\": 1, \"fareAmount\": 1, \"passengerFee\": -4000, ".formatted(UUID.randomUUID());
        send(passenger, key(), input(1, 1).replaceFirst("\\{", extras)).andExpect(jsonPath("$.code").value("PRICE_CHANGED"));
        var id = id(send(passenger, key(), input(4500, 1).replaceFirst("\\{", extras)).andExpect(status().isCreated()).andExpect(jsonPath("$.total").value(4500)));
        var payment = id(as(passenger, post("/api/v1/payments/initialize").content(payFor(id).replaceFirst("\\{", "{\"amount\": 1, "))).andExpect(status().isOk()));
        assertThat(jdbc.sql("SELECT amount::int FROM payments WHERE id = ?::uuid").param(payment).query(Integer.class).single()).isEqualTo(4500);
        as(passenger, put(MINE + "/" + trip + "/price").content("{\"seatPrice\": 1}")).andExpect(status().is4xxClientError());
    }

    @Test
    void theDatabaseRefusesAnotherPriceToo() {
        for (var price : List.of("t.seat_price - 1", "t.seat_price + 1")) {
            assertThatThrownBy(() -> jdbc.sql("""
                    INSERT INTO cs_bookings (reference, trip_id, passenger_id, seat_count, seat_price, fare_amount, commission_rule_id, cancellation_rule_id, hold_expires_at)
                    SELECT 'CS-TEST', t.id, u.id, 1, %1$s, %1$s, (business_rule('COMMISSION', t.owner_id, 'CAR_SHARING', now())).id,
                      (business_rule('CANCELLATION', t.owner_id, 'CAR_SHARING', now())).id, now() + interval '1 minute'
                    FROM cs_trips t, users u WHERE t.id = ?::uuid AND u.phone = ?
                    """.formatted(price)).params(trip, passenger.phone()).update()).hasMessageContaining("exactly the published price");
        }
    }

    @Test
    void theOldAddressesAreGone() throws Exception {
        var id = UUID.randomUUID();
        for (var path : List.of("trips/" + trip + "/offers", "offers/" + id + "/counter", "offers/" + id + "/accept", "offers/" + id + "/refuse", "offers/" + id + "/withdraw")) {
            as(passenger, post("/api/v1/car-sharing/" + path).content(OFFER)).andExpect(GONE);
        }
        for (var action : List.of("counter", "accept", "refuse")) {
            as(owner, post("/api/v1/car-sharing/owner/offers/" + id + "/" + action).content(OFFER)).andExpect(GONE);
        }
        for (var path : List.of("offers", "offers/" + id)) {
            as(passenger, get("/api/v1/car-sharing/" + path)).andExpect(GONE);
            as(owner, get("/api/v1/car-sharing/owner/" + path)).andExpect(GONE);
        }
        as(admin, get("/api/v1/admin/car-sharing/offers")).andExpect(GONE);
        assertThat(mappings.getHandlerMethods().keySet().stream().flatMap(info -> info.getPatternValues().stream()).filter(path -> path.contains("car-sharing")))
                .isNotEmpty().noneMatch(path -> path.matches(".*(offers|negotiat|counter|bid).*"));
        assertThat(jdbc.sql("SELECT count(*) FROM cs_offers").query(Integer.class).single()).isZero();
    }

    @Test
    void tripsSayNothingAboutBargaining() throws Exception {
        as(owner, put(MINE + "/" + trip + "/price").content("{\"seatPrice\": 4500, \"negotiable\": true}")).andExpect(status().isOk())
                .andExpect(jsonPath("$.negotiable").doesNotExist());
        as(passenger, get(SEARCH + "/" + trip)).andExpect(jsonPath("$.offer.seatPrice").value(4500)).andExpect(jsonPath("$.offer.negotiable").doesNotExist())
                .andExpect(jsonPath("$.lowestOffer").doesNotExist());
        as(admin, get("/api/v1/admin/business-rules")).andExpect(status().isOk()).andExpect(jsonPath("$[*].key").value(not(hasItem("CS_NEGOTIATION"))));
        as(admin, post("/api/v1/admin/business-rules").content("""
                {"scope": "CAR_SHARING", "startsOn": "%s", "changes": [{"key": "CS_NEGOTIATION",
                 "value": {"enabled": true, "lowestOfferPercent": 70, "maxCounterOffers": 3, "answerHours": 12}}]}""".formatted(java.time.LocalDate.now().plusDays(3))))
                .andExpect(jsonPath("$.code").value("RULE_UNKNOWN"));
        assertThat(jdbc.sql("SELECT count(*) FROM business_rules WHERE rule_key = 'CS_NEGOTIATION' AND upper(effective) IS NULL").query(Integer.class).single()).isZero();
    }

    @Test
    void oldMessagesAboutOffersAreNotShown() throws Exception {
        jdbc.sql("""
                INSERT INTO notifications (user_id, audience, code, texts, link)
                SELECT id, 'PASSENGER', 'OFFER_COUNTERED', '{"en": {"title": "Old", "text": "Old"}, "ta": {}, "si": {}}', 'CAR_OFFERS' FROM users WHERE phone = ?
                """).param(passenger.phone()).update();
        as(passenger, get("/api/v1/notifications?audience=PASSENGER&language=en")).andExpect(status().isOk()).andExpect(content().string("[]"));
        as(passenger, get("/api/v1/notifications/unread?audience=PASSENGER")).andExpect(jsonPath("$.count").value(0));
    }

    @Test
    void theOldRecordIsClosed() {
        assertThatThrownBy(() -> jdbc.sql("INSERT INTO cs_offers (trip_id, passenger_id, seat_count) SELECT ?::uuid, id, 1 FROM users WHERE phone = ?")
                .params(trip, passenger.phone()).update()).isInstanceOf(DataAccessException.class).hasMessageContaining("closed record");
        assertThatThrownBy(() -> jdbc.sql("TRUNCATE cs_offers CASCADE").update()).isInstanceOf(DataAccessException.class);
    }
}
