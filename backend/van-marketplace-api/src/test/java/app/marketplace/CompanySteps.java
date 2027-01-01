package app.marketplace;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.multipart;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import app.marketplace.common.security.AccessTokens;
import app.marketplace.notifications.SmsSender;
import com.jayway.jsonpath.JsonPath;
import java.io.ByteArrayOutputStream;
import java.nio.charset.StandardCharsets;
import java.nio.file.Path;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.ThreadLocalRandom;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.stream.Collectors;
import org.junit.jupiter.api.BeforeEach;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.context.annotation.Primary;
import org.springframework.http.HttpMethod;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;

/** Real steps for tests that need companies, vans and drivers, from registration to approval. */
@IntegrationTest
@Import(CompanySteps.Phones.class)
abstract class CompanySteps {

    static final Map<String, String> SENT = new ConcurrentHashMap<>();
    /** Never the same number twice in one run, and another start each time, because the database may still hold the last run. */
    private static final AtomicInteger NUMBERS = new AtomicInteger(ThreadLocalRandom.current().nextInt(10_000_000, 90_000_000));
    static final LocalDate TODAY = LocalDate.now(ZoneId.of("Asia/Colombo"));
    static final byte[] PNG = {(byte) 0x89, 'P', 'N', 'G', 0x0D, 0x0A, 0x1A, 0x0A, 1, 2, 3};

    @TestConfiguration
    static class Phones {
        @Bean
        @Primary
        SmsSender testPhones() {
            return SENT::put;
        }
    }

    record Person(UUID id, String phone, String token) {}

    @Autowired
    MockMvc mvc;

    @Autowired
    JdbcClient jdbc;

    @Autowired
    AccessTokens tokens;

    @Value("${marketplace.files.directory}")
    Path directory;

    Person owner;
    Person admin;

    @BeforeEach
    void people() {
        owner = person("PASSENGER");
        admin = person("ADMIN");
    }

    static final String COMPANY = """
            {"type": "BUSINESS", "fullName": "Sivan Kumar", "businessName": "Nila Travels", "businessRegistrationNumber": "PV 0000",
             "identityNumber": "199012345678", "address": "1 Temple Road", "town": "Jaffna"}""";

    static String newPhone() {
        return "+947" + NUMBERS.incrementAndGet();
    }

    Person person(String role) {
        var phone = newPhone();
        var id = jdbc.sql("INSERT INTO users (full_name, phone, locale) VALUES ('Test Person', ?, 'en') RETURNING id").param(phone).query(UUID.class).single();
        jdbc.sql("INSERT INTO user_roles (user_id, role_code) VALUES (?, ?)").params(id, role).update();
        return new Person(id, phone, tokens.issue(id, List.of(role)));
    }

    ResultActions as(Person person, MockHttpServletRequestBuilder request) throws Exception {
        return mvc.perform(request.header("Authorization", "Bearer " + person.token).contentType(MediaType.APPLICATION_JSON));
    }

    /** What the apps showed this person, the oldest first. */
    List<String> told(Person person, String audience) {
        return jdbc.sql("SELECT code FROM notifications WHERE user_id = ? AND audience = ? ORDER BY created_at, id").params(person.id(), audience).query(String.class).list();
    }

    /** The admin lets the owner and the driver see who travels. */
    ResultActions release(String service, String trip) throws Exception {
        return as(admin, post("/api/v1/admin/passenger-releases/" + service + "/trips/" + trip));
    }

    ResultActions upload(Person person, String url, byte[] file) throws Exception {
        return mvc.perform(multipart(url).file(new MockMultipartFile("file", "x.png", "image/png", file)).header("Authorization", "Bearer " + person.token));
    }

    ResultActions decide(String what, String id, String body) throws Exception {
        return as(admin, post("/api/v1/admin/%s/%s/decision".formatted(what, id)).content(body));
    }

    List<String> roles(Person person) {
        return jdbc.sql("SELECT role_code FROM user_roles WHERE user_id = ?").param(person.id).query(String.class).list();
    }

    ResultActions registerCompany(Person person) throws Exception {
        return as(person, post("/api/v1/owner").content(COMPANY));
    }

    void companyPapers(Person person) throws Exception {
        for (var type : List.of("IDENTITY_FRONT", "IDENTITY_BACK", "ADDRESS_PROOF", "BUSINESS_REGISTRATION")) {
            upload(person, "/api/v1/owner/documents?type=" + type, PNG).andExpect(status().isCreated());
        }
    }

    String approvedCompany(Person person) throws Exception {
        registerCompany(person);
        companyPapers(person);
        as(person, post("/api/v1/owner/submit")).andExpect(status().isOk());
        decide("owners", companyId(person), "{\"decision\": \"APPROVE\"}").andExpect(status().isOk());
        return companyId(person);
    }

    String companyId(Person person) {
        return jdbc.sql("SELECT id::text FROM owners WHERE user_id = ?").param(person.id).query(String.class).single();
    }

    /** Another number for every company, as in real life. An admin sees when two companies use the same account. */
    static String accountNumber() {
        return ThreadLocalRandom.current().nextInt(200_000, 1_000_000) + "7890";
    }

    ResultActions bank(Person person, String number) throws Exception {
        return as(person, post("/api/v1/owner/bank-accounts").content("""
                {"bankCode": "7010", "branchCode": "012", "branchName": "Jaffna", "accountNumber": "%s", "holderName": "Sivan Kumar"}""".formatted(number)));
    }

    String bankAccount(String status) {
        return jdbc.sql("SELECT id::text FROM owner_bank_accounts WHERE owner_id = ?::uuid AND status = ?").params(companyId(owner), status)
                .query(String.class).single();
    }

    String invite(Person company, Person driver) throws Exception {
        var answer = as(company, post("/api/v1/drivers").content("{\"fullName\": \"R. Nathan\", \"phone\": \"%s\"}".formatted(driver.phone)))
                .andExpect(status().isCreated()).andReturn().getResponse().getContentAsString();
        return JsonPath.read(answer, "$.id");
    }

    ResultActions join(Person driver) throws Exception {
        return as(driver, put("/api/v1/driver/profile")
                .content("{\"fullName\": \"R. Nathan\", \"licenceNumber\": \"B%d\"}".formatted(NUMBERS.incrementAndGet())));
    }

    void driverPapers(Person driver) throws Exception {
        upload(driver, "/api/v1/driver/documents?type=LICENCE_FRONT&expiresOn=" + TODAY.plusYears(2), PNG).andExpect(status().isCreated());
        upload(driver, "/api/v1/driver/documents?type=LICENCE_BACK", PNG).andExpect(status().isCreated());
        upload(driver, "/api/v1/driver/documents?type=PHOTO", PNG).andExpect(status().isCreated());
    }

    String approvedDriver(Person company, Person driver) throws Exception {
        var id = invite(company, driver);
        join(driver);
        driverPapers(driver);
        as(driver, post("/api/v1/driver/submit")).andExpect(status().isOk());
        approveDriver(id).andExpect(status().isOk());
        return id;
    }

    ResultActions approveDriver(String id) throws Exception {
        return decide("drivers", id, "{\"decision\": \"APPROVE\", \"licenceClass\": \"D\", \"licenceExpiresOn\": \"%s\", \"acceptedDocuments\": [%s]}"
                .formatted(TODAY.plusYears(2), waitingPapers("drivers", id, "$.documents")));
    }

    String waitingPapers(String what, String id, String path) throws Exception {
        var check = as(admin, get("/api/v1/admin/" + what + "/" + id)).andReturn().getResponse().getContentAsString();
        return JsonPath.<List<String>>read(check, path + "[?(@.status == 'PENDING')].id").stream().map(paper -> "\"" + paper + "\"").collect(Collectors.joining(","));
    }

    static String number() {
        var number = NUMBERS.incrementAndGet();
        var letters = number / 10_000;
        return "%c%c%c-%04d".formatted('A' + letters / 26 / 14 % 26, 'A' + letters / 26 % 14, 'A' + letters % 26, number % 10_000);
    }

    String vehicleInput(String number, int seats, boolean ac) {
        var variant = jdbc.sql("SELECT id::text FROM vehicle_variants WHERE active LIMIT 1").query(String.class).single();
        return """
                {"variantId": "%s", "registrationNumber": "%s", "manufactureYear": 2014, "passengerSeats": %d, "airConditioned": %s, "features": {}}"""
                .formatted(variant, number, seats, ac);
    }

    ResultActions addVehicle(Person person, int seats) throws Exception {
        return as(person, post("/api/v1/vehicles").content(vehicleInput(number(), seats, true)));
    }

    String vehicle(Person person, int seats) throws Exception {
        return JsonPath.read(addVehicle(person, seats).andExpect(status().isCreated()).andReturn().getResponse().getContentAsString(), "$.id");
    }

    void vehiclePapers(Person person, String id) throws Exception {
        var url = "/api/v1/vehicles/" + id + "/documents?type=";
        upload(person, url + "REGISTRATION", PNG).andExpect(status().isCreated());
        upload(person, url + "INSURANCE&expiresOn=" + TODAY.plusMonths(6), PNG).andExpect(status().isCreated());
        upload(person, url + "REVENUE_LICENCE&expiresOn=" + TODAY.plusMonths(6), PNG).andExpect(status().isCreated());
    }

    void photos(Person person, String id) throws Exception {
        for (var view : List.of("FRONT", "BACK", "LEFT", "RIGHT", "INSIDE_FRONT", "INSIDE_SEATS")) {
            savePhoto(person, id, view).andExpect(status().isOk());
        }
    }

    ResultActions savePhoto(Person person, String id, String view) throws Exception {
        return mvc.perform(multipart(HttpMethod.PUT, "/api/v1/vehicles/" + id + "/images/" + view).file(new MockMultipartFile("file", jpeg()))
                .header("Authorization", "Bearer " + person.token));
    }

    String approvedVehicle(Person person) throws Exception {
        var id = vehicle(person, 14);
        vehiclePapers(person, id);
        photos(person, id);
        as(person, post("/api/v1/vehicles/" + id + "/submit")).andExpect(status().isOk());
        decide("vehicles", id, approval(14, false, 14, waitingPapers("vehicles", id, "$.vehicle.documents"))).andExpect(status().isOk());
        return id;
    }

    static String approval(int printed, boolean withDriver, int verified, String papers) {
        return "{\"decision\": \"APPROVE\", \"printedSeats\": %d, \"printedNumberCountsDriver\": %s, \"verifiedSeats\": %d, \"acceptedDocuments\": [%s]}"
                .formatted(printed, withDriver, verified, papers);
    }

    ResultActions assign(String van, String role, String driver) throws Exception {
        return as(owner, post("/api/v1/vehicles/" + van + "/driver-assignments/" + role).content("{\"driverId\": \"%s\"}".formatted(driver)));
    }

    /** A person who is approved to share cars and drives them. */
    void approvedCarOwner(Person person) throws Exception {
        as(person, post("/api/v1/owner").content("""
                {"type": "INDIVIDUAL", "fullName": "Sivan Kumar", "identityNumber": "199012345678", "carSharingOnly": true}""")).andExpect(status().isCreated());
        as(person, put("/api/v1/car-sharing/emergency-contact").content("{\"phone\": \"+94771234567\"}")).andExpect(status().isOk());
        for (var type : List.of("IDENTITY_FRONT", "IDENTITY_BACK", "BANK_PROOF")) {
            upload(person, "/api/v1/owner/documents?type=" + type, PNG).andExpect(status().isCreated());
        }
        as(person, post("/api/v1/owner/submit")).andExpect(status().isOk());
        bank(person, accountNumber()).andExpect(status().isCreated());
        var driver = invite(person, person);
        join(person);
        driverPapers(person);
        as(person, post("/api/v1/driver/submit")).andExpect(status().isOk());
        as(person, post("/api/v1/car-sharing/owner/submit")).andExpect(status().isOk());
        var id = companyId(person);
        decide("owners", id, "{\"decision\": \"APPROVE\"}").andExpect(status().isOk());
        approveDriver(driver).andExpect(status().isOk());
        var account = jdbc.sql("SELECT id::text FROM owner_bank_accounts WHERE owner_id = ?::uuid").param(id).query(String.class).single();
        decide("bank-accounts", account, "{\"approved\": true}").andExpect(status().isOk());
        decide("car-sharing/owners", id, "{\"decision\": \"APPROVE\"}").andExpect(status().isOk());
    }

    /** A car with four passenger seats, of which this many may be shared. */
    String approvedCar(Person person, int shared) throws Exception {
        var car = vehicle(person, 4);
        vehiclePapers(person, car);
        photos(person, car);
        as(person, post("/api/v1/vehicles/" + car + "/submit")).andExpect(status().isOk());
        as(person, post("/api/v1/car-sharing/cars/" + car + "/submit")).andExpect(status().isOk());
        decide("vehicles", car, approval(5, true, 4, waitingPapers("vehicles", car, "$.vehicle.documents"))).andExpect(status().isOk());
        decide("car-sharing/cars", car, "{\"decision\": \"APPROVE\", \"maxSharedSeats\": %d}".formatted(shared)).andExpect(status().isOk());
        return car;
    }

    int waitingCompanies() throws Exception {
        return JsonPath.read(as(admin, get("/api/v1/admin/dashboard")).andExpect(status().isOk()).andReturn().getResponse().getContentAsString(), "$.companies.count");
    }

    /** The parts of a photo from a phone: a header, the camera data with the place, and the picture. */
    static byte[] jpeg() {
        var out = new ByteArrayOutputStream();
        out.writeBytes(new byte[] {(byte) 0xFF, (byte) 0xD8});
        part(out, 0xE0, "JFIF");
        part(out, 0xE1, "Exif GPS 9.66 80.02");
        out.writeBytes(new byte[] {(byte) 0xFF, (byte) 0xDA, 0, 2});
        out.writeBytes("picture".getBytes(StandardCharsets.US_ASCII));
        return out.toByteArray();
    }

    static void part(ByteArrayOutputStream out, int marker, String text) {
        out.writeBytes(new byte[] {(byte) 0xFF, (byte) marker, 0, (byte) (text.length() + 2)});
        out.writeBytes(text.getBytes(StandardCharsets.US_ASCII));
    }
}
