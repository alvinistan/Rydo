package app.marketplace;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.multipart;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.request;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.TreeMap;
import java.util.TreeSet;
import java.util.UUID;
import java.util.stream.Collectors;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.http.HttpMethod;
import org.springframework.http.MediaType;
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.web.servlet.mvc.method.annotation.RequestMappingHandlerMapping;

/** Goes through every address that the server has, so a new one cannot be forgotten. */
class AccessTest extends TravelSteps {

    /** What anybody may use. A new address here is a decision. */
    private static final List<String> OPEN = List.of(
            "GET /api/v1/car-sharing/status", "GET /api/v1/car-sharing/trips", "GET /api/v1/car-sharing/trip-days", "GET /api/v1/car-sharing/trips/{id}", "GET /api/v1/car-sharing/trips/{id}/owner",
            "GET /api/v1/car-sharing/trips/{id}/photos/{view}",
            "GET /api/v1/config", "GET /api/v1/places", "GET /api/v1/places/nearby", "GET /api/v1/places/{id}", "GET /api/v1/routes/travel", "GET /api/v1/trips/search",
            "GET /api/v1/trips/{id}/offer", "GET /api/v1/trips/{id}/reviews", "POST /api/v1/auth/invitation", "POST /api/v1/auth/login", "POST /api/v1/auth/logout", "POST /api/v1/auth/otp/request",
            "POST /api/v1/auth/otp/verify", "POST /api/v1/auth/refresh", "POST /api/v1/car-sharing/shared-trip", "POST /api/v1/payments/webhooks/{provider}",
            "POST /api/v1/tracking/shared");

    /** Strangers at these are in DailyServicesTest, FullVanHireTest, PlacesAndRoutesTest, PayoutsTest, ComplaintsTest and CompanyRegistrationTest. */
    private static final List<String> ELSEWHERE = List.of("/scheduled-services/", "/private-hires/", "/additional-charges/", "/owner/");

    private static final String NOBODY = UUID.randomUUID().toString();

    /** Right in form, so that the refusal comes from the check of the person and not from the check of the text. */
    private static final Map<String, String> BODIES = Map.ofEntries(
            Map.entry("/change", "{\"tripId\": \"" + NOBODY + "\", \"price\": 100}"),
            Map.entry("/use", "{\"tripId\": \"" + NOBODY + "\", \"price\": 100}"),
            Map.entry("/other-trip", "{\"tripId\": \"" + NOBODY + "\"}"),
            Map.entry("/review", "{\"rating\": 5, \"praise\": [\"ON_TIME\"]}"),
            Map.entry("/additional-charges", "{\"type\": \"WAITING\", \"note\": \"Waited 1 hour\", \"amount\": 1500}"),
            Map.entry("/boarding", "{\"method\": \"SCAN\", \"ticket\": \"text\"}"),
            Map.entry("/trips/{id}/cash/corrections", "{\"receipt\": \"RC-AAAAAAAA\", \"reason\": \"Wrong\"}"),
            Map.entry("/trips/{id}/cash", "{\"id\": \"" + NOBODY + "\", \"booking\": \"BK-AAAAA\", \"amount\": 100}"),
            Map.entry("/location", "{\"points\": [{\"ageMs\": 0, \"latitude\": 7, \"longitude\": 80}]}"),
            Map.entry("/missed", "{\"booking\": \"BK-AAAAA\"}"),
            Map.entry("/availability", "{\"from\": \"" + TODAY.plusDays(1) + "\", \"to\": \"" + TODAY.plusDays(2) + "\"}"),
            Map.entry("/messages", "{\"text\": \"Hello\"}"),
            Map.entry("/test-result", "{\"paid\": true}"),
            Map.entry("/replace-driver", "{\"driverId\": \"" + NOBODY + "\", \"reason\": \"Ill\"}"),
            Map.entry("/trips/{id}/cancel", "{\"reason\": \"The van broke down\"}"),
            Map.entry("/publish", "{\"driverId\": \"" + NOBODY + "\"}"),
            Map.entry("/transfers", "{\"toTripId\": \"" + NOBODY + "\"}"),
            Map.entry("/backup", "{\"driverId\": \"" + NOBODY + "\"}"),
            Map.entry("/primary", "{\"driverId\": \"" + NOBODY + "\"}"),
            Map.entry("/trips/{id}/seats", "{\"closedSeats\": []}"),
            Map.entry("/seat-layout", "{\"seats\": [{\"row\": 1, \"column\": 1, \"kind\": \"NORMAL\"}]}"),
            Map.entry("/status", "{\"status\": \"UNAVAILABLE\"}"));

    @Autowired
    @Qualifier("requestMappingHandlerMapping")
    RequestMappingHandlerMapping handlers;

    private TreeSet<String> addresses() {
        return handlers.getHandlerMethods().keySet().stream().flatMap(info -> info.getPatternValues().stream()
                        .filter(path -> path.startsWith("/api/v1/") && !path.startsWith("/api/v1/docs") && !path.startsWith("/api/v1/openapi"))
                        .flatMap(path -> info.getMethodsCondition().getMethods().stream().map(method -> method + " " + path)))
                .collect(Collectors.toCollection(TreeSet::new));
    }

    @Test
    void withoutLoginOnlyTheOpenAddressesAnswer() throws Exception {
        var open = new TreeSet<String>();
        for (var address : addresses()) {
            var answer = mvc.perform(request(method(address), path(address, NOBODY))).andReturn().getResponse();
            // Login itself says that nobody is logged in, and the catalogue is open as a whole.
            if (answer.getStatus() != 401 || address.contains("/auth/")) {
                open.add(address);
            }
        }
        assertThat(open.stream().filter(address -> !address.startsWith("GET /api/v1/vehicle-catalogue/"))).containsExactlyElementsOf(new TreeSet<>(OPEN));
    }

    @Test
    void adminAddressesRefuseEverybodyElse() throws Exception {
        var people = List.of(person("PASSENGER"), person("OWNER"), person("DRIVER"), person("SUPPORT"));
        var admin = addresses().stream().filter(address -> address.contains("/admin/")).toList();
        assertThat(admin).hasSizeGreaterThan(50);
        for (var address : admin) {
            for (var person : people) {
                assertThat(as(person, request(method(address), path(address, NOBODY))).andReturn().getResponse().getStatus()).as(address).isEqualTo(403);
            }
        }
    }

    @Test
    void anotherCompanyAndPassengerReachNothingOfATrip() throws Exception {
        var trip = trip(owner, Instant.now().plus(Duration.ofDays(3)), 4800, true, "Colombo", "Jaffna");
        var passenger = person("PASSENGER");
        var booking = paid(passenger, trip, false, 2);
        var help = read(as(passenger, post("/api/v1/help").content("{\"topic\": \"OTHER\", \"text\": \"Hello\"}")).andExpect(status().isCreated()), "$.id");
        var ids = Map.of(
                "/driver/documents/", one("SELECT id::text FROM driver_documents WHERE driver_id = (SELECT driver_id FROM trip_assignments WHERE trip_id = ?::uuid) LIMIT 1", trip),
                "/driver/trips/", trip, "/trips/", trip, "/bookings/", booking, "/help/", help,
                "/payments/", one("SELECT id::text FROM payments WHERE booking_id = ?::uuid", booking),
                "/vehicles/", one("SELECT vehicle_id::text FROM trips WHERE id = ?::uuid", trip),
                "/drivers/", one("SELECT driver_id::text FROM trip_assignments WHERE trip_id = ?::uuid", trip));

        // An approved company with its own van and driver, whose owner also travels and drives.
        var stranger = person("PASSENGER");
        trip(stranger, Instant.now().plus(Duration.ofDays(3)), 4800, true, "Colombo", "Jaffna");
        var alone = person("PASSENGER");
        var before = state(trip);
        var reached = new TreeMap<String, Integer>();
        int tried = 0;
        for (var address : addresses()) {
            var start = address.substring(address.indexOf("/api/v1") + "/api/v1".length());
            if (!address.contains("{id}") || OPEN.contains(address) || start.startsWith("/admin/") || start.startsWith("/car-sharing/")
                    || ELSEWHERE.stream().anyMatch(start::startsWith)) {
                continue;
            }
            var id = ids.entrySet().stream().filter(entry -> start.startsWith(entry.getKey())).findFirst().orElseThrow(() -> new AssertionError("No example for " + address)).getValue();
            for (var person : List.of(stranger, alone)) {
                tried++;
                var answer = (start.endsWith("/documents") || start.contains("/images/")) && !address.startsWith("GET")
                        ? mvc.perform(multipart(method(address), path(address, id) + "?type=INSURANCE&expiresOn=" + TODAY.plusDays(90))
                                .file(new MockMultipartFile("file", "x.png", "image/png", start.contains("/images/") ? jpeg() : PNG)).header("Authorization", "Bearer " + person.token())).andReturn().getResponse()
                        : as(person, request(method(address), path(address, id)).contentType(MediaType.APPLICATION_JSON).content(body(address))).andReturn().getResponse();
                if (answer.getStatus() != 403 && answer.getStatus() != 404 && !answer.getContentAsString().equals("[]")) {
                    reached.put(address + " " + answer.getContentAsString(), answer.getStatus());
                }
            }
        }
        assertThat(reached).isEmpty();
        assertThat(tried).isGreaterThan(80);
        assertThat(state(trip)).isEqualTo(before);
    }

    private String body(String address) {
        if (address.equals("PUT /api/v1/trips/{id}")) {
            return "{\"fromId\": \"%s\", \"toId\": \"%s\", \"departsAt\": \"%s\", \"arrivesAt\": \"%s\", \"stops\": [], \"vehicleId\": \"%s\", \"mode\": \"SEAT_ONLY\", \"seatPrice\": 1, \"acceptsTransfers\": true}"
                    .formatted(place("Colombo"), place("Jaffna"), Instant.now().plus(Duration.ofDays(9)), Instant.now().plus(Duration.ofDays(10)), NOBODY);
        }
        if (address.equals("PUT /api/v1/vehicles/{id}")) {
            return vehicleInput(number(), 9, true);
        }
        return BODIES.entrySet().stream().filter(entry -> address.endsWith(entry.getKey())).map(Map.Entry::getValue).findFirst().orElse("{}");
    }

    private String state(String trip) {
        return one("""
                SELECT concat(t.status, t.updated_at, t.seat_price, v.operating_status, v.updated_at, (SELECT string_agg(s.state, ',' ORDER BY s.seat_no) FROM trip_seats s WHERE s.trip_id = t.id),
                  (SELECT string_agg(b.status, ',') FROM bookings b WHERE b.trip_id = t.id)) FROM trips t JOIN vehicles v ON v.id = t.vehicle_id WHERE t.id = ?::uuid""", trip);
    }

    private String one(String sql, String id) {
        return jdbc.sql(sql).param(id).query(String.class).single();
    }

    private static HttpMethod method(String address) {
        return HttpMethod.valueOf(address.substring(0, address.indexOf(' ')));
    }

    private static String path(String address, String id) {
        return address.substring(address.indexOf(' ') + 1).replace("{id}", id).replace("{view}", "FRONT").replaceAll("\\{[a-zA-Z]+}", NOBODY);
    }
}
