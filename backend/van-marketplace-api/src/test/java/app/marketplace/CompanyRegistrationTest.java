package app.marketplace;

import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.containsInAnyOrder;
import static org.hamcrest.Matchers.empty;
import static org.hamcrest.Matchers.hasItem;
import static org.hamcrest.Matchers.hasSize;
import static org.hamcrest.Matchers.not;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.multipart;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import app.marketplace.common.security.AccessTokens;
import app.marketplace.notifications.SmsSender;
import com.jayway.jsonpath.JsonPath;
import java.io.ByteArrayOutputStream;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.Callable;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.Executors;
import java.util.concurrent.ThreadLocalRandom;
import java.util.stream.Collectors;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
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

/** Companies, drivers and vehicles from registration to approval. Saved for real, because the history depends on time. */
@IntegrationTest
@Import(CompanyRegistrationTest.Phones.class)
class CompanyRegistrationTest {

    private static final Map<String, String> SENT = new ConcurrentHashMap<>();
    private static final LocalDate TODAY = LocalDate.now(ZoneId.of("Asia/Colombo"));
    private static final byte[] PNG = {(byte) 0x89, 'P', 'N', 'G', 0x0D, 0x0A, 0x1A, 0x0A, 1, 2, 3};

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

    private Person owner;
    private Person admin;

    @BeforeEach
    void people() {
        owner = person("PASSENGER");
        admin = person("ADMIN");
    }

    // ---- companies

    @Test
    void aCompanyIsRegisteredCheckedAndApproved() throws Exception {
        as(owner, get("/api/v1/owner")).andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("NO_COMPANY"));
        registerCompany(owner).andExpect(status().isCreated()).andExpect(jsonPath("$.status").value("DRAFT"))
                .andExpect(jsonPath("$.phone").value(owner.phone))
                .andExpect(jsonPath("$.missing", containsInAnyOrder("IDENTITY_FRONT", "IDENTITY_BACK", "ADDRESS_PROOF", "BUSINESS_REGISTRATION")));
        assertThat(roles(owner)).contains("OWNER");
        registerCompany(owner).andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("COMPANY_EXISTS"));
        as(owner, post("/api/v1/owner/submit")).andExpect(status().isUnprocessableContent()).andExpect(jsonPath("$.code").value("DOCUMENTS_MISSING"));

        companyPapers(owner);
        as(owner, post("/api/v1/owner/submit")).andExpect(status().isOk()).andExpect(jsonPath("$.status").value("PENDING"));
        upload(owner, "/api/v1/owner/documents?type=OTHER", PNG).andExpect(status().isConflict());

        var id = companyId(owner);
        as(admin, get("/api/v1/admin/owners?status=PENDING")).andExpect(status().isOk()).andExpect(jsonPath("$[*].id", hasItem(id)));
        var check = as(admin, get("/api/v1/admin/owners/" + id)).andExpect(jsonPath("$.identityNumber").value("199012345678")).andReturn();
        var paper = JsonPath.<List<String>>read(check.getResponse().getContentAsString(), "$.documents[?(@.type == 'IDENTITY_FRONT')].id").getFirst();
        decide("owners", id, "{\"decision\": \"MORE_INFO\", \"refusedDocuments\": [\"%s\"]}".formatted(paper)).andExpect(status().isUnprocessableContent());
        decide("owners", id, "{\"decision\": \"MORE_INFO\", \"message\": \"Not readable\", \"refusedDocuments\": [\"%s\"]}".formatted(paper))
                .andExpect(status().isOk());
        as(owner, get("/api/v1/owner")).andExpect(jsonPath("$.status").value("MORE_INFO")).andExpect(jsonPath("$.message").value("Not readable"))
                .andExpect(jsonPath("$.missing", containsInAnyOrder("IDENTITY_FRONT")));

        upload(owner, "/api/v1/owner/documents?type=IDENTITY_FRONT", PNG).andExpect(status().isCreated());
        as(owner, post("/api/v1/owner/submit")).andExpect(status().isOk());
        decide("owners", id, "{\"decision\": \"APPROVE\"}").andExpect(status().isOk()).andExpect(jsonPath("$.status").value("VERIFIED"))
                .andExpect(jsonPath("$.history", hasSize(4)));
        decide("owners", id, "{\"decision\": \"APPROVE\"}").andExpect(status().isConflict());
        as(owner, put("/api/v1/owner").content(COMPANY)).andExpect(status().isConflict());
        assertThat(jdbc.sql("SELECT action FROM audit_logs WHERE entity_id = ?::uuid").param(id).query(String.class).list())
                .contains("REGISTER", "SUBMIT", "MORE_INFO", "APPROVE", "VIEW");
    }

    @Test
    void aSuspendedCompanyCanLookButNotChange() throws Exception {
        var id = approvedCompany(owner);
        decide("owners", id, "{\"decision\": \"SUSPEND\", \"message\": \"False papers\"}").andExpect(status().isOk());
        as(owner, get("/api/v1/owner")).andExpect(jsonPath("$.status").value("SUSPENDED")).andExpect(jsonPath("$.message").value("False papers"));
        addVehicle(owner, 14).andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("COMPANY_SUSPENDED"));
        decide("owners", id, "{\"decision\": \"RESTORE\"}").andExpect(jsonPath("$.status").value("VERIFIED"));
    }

    @Test
    void anAdminCannotCheckTheirOwnCompany() throws Exception {
        registerCompany(admin);
        companyPapers(admin);
        as(admin, post("/api/v1/owner/submit")).andExpect(status().isOk());
        decide("owners", companyId(admin), "{\"decision\": \"APPROVE\"}").andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("OWN_CHECK"));
    }

    @Test
    void papersAreEncryptedAndOnlyTheirOwnerAndAdminsOpenThem() throws Exception {
        registerCompany(owner);
        var answer = upload(owner, "/api/v1/owner/documents?type=IDENTITY_FRONT", PNG).andReturn().getResponse().getContentAsString();
        var id = JsonPath.<String>read(answer, "$.id");
        as(owner, get("/api/v1/owner/documents/" + id)).andExpect(status().isOk()).andExpect(content().bytes(PNG))
                .andExpect(content().contentType("image/png"));
        var key = jdbc.sql("SELECT storage_key FROM owner_documents WHERE id = ?::uuid").param(id).query(String.class).single();
        assertThat(new String(Files.readAllBytes(directory.resolve(key)), StandardCharsets.ISO_8859_1)).doesNotContain("PNG");

        var stranger = person("PASSENGER");
        registerCompany(stranger);
        as(stranger, get("/api/v1/owner/documents/" + id)).andExpect(status().isNotFound());
        as(owner, get("/api/v1/admin/owners/" + companyId(owner))).andExpect(status().isForbidden());
        mvc.perform(get("/api/v1/owner")).andExpect(status().isUnauthorized());
    }

    @Test
    void theContentOfAFileDecidesNotItsName() throws Exception {
        registerCompany(owner);
        upload(owner, "/api/v1/owner/documents?type=OTHER", "<html><script>".getBytes(StandardCharsets.UTF_8))
                .andExpect(status().isUnsupportedMediaType()).andExpect(jsonPath("$.code").value("FILE_TYPE_REFUSED"));
    }

    // ---- bank accounts

    @Test
    void aNewBankAccountReplacesTheOldOneOnlyWhenItIsApproved() throws Exception {
        registerCompany(owner);
        bank(owner, "1234567890").andExpect(status().isUnprocessableContent()).andExpect(jsonPath("$.code").value("BANK_PROOF_MISSING"));
        upload(owner, "/api/v1/owner/documents?type=BANK_PROOF", PNG);
        bank(owner, "1234567890").andExpect(status().isCreated()).andExpect(jsonPath("$.bankAccounts[0].lastDigits").value("7890"))
                .andExpect(jsonPath("$.bankAccounts[0].bankName").value("Bank of Ceylon"));
        assertThat(SENT.get(owner.phone)).contains("7890");
        bank(owner, "5555555555").andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("BANK_ACCOUNT_WAITING"));
        assertThat(jdbc.sql("SELECT account_number_encrypted FROM owner_bank_accounts WHERE owner_id = ?::uuid").param(companyId(owner))
                .query(String.class).single()).doesNotContain("1234567890");

        var first = bankAccount("PENDING");
        as(admin, get("/api/v1/admin/bank-accounts/" + first)).andExpect(jsonPath("$.accountNumber").value("1234567890"))
                .andExpect(jsonPath("$.alsoUsedBy", not(hasItem("Nila Travels"))));
        as(admin, get("/api/v1/admin/bank-accounts/" + first + "/proof")).andExpect(content().bytes(PNG));
        decide("bank-accounts", first, "{\"approved\": true}").andExpect(jsonPath("$.status").value("VERIFIED"));
        decide("bank-accounts", first, "{\"approved\": true}").andExpect(status().isConflict());

        bank(owner, "9876543210").andExpect(status().isUnprocessableContent());
        upload(owner, "/api/v1/owner/documents?type=BANK_PROOF", PNG);
        bank(owner, "9876543210").andExpect(status().isCreated());
        assertThat(bankAccount("VERIFIED")).isEqualTo(first);
        decide("bank-accounts", bankAccount("PENDING"), "{\"approved\": true}").andExpect(status().isOk());
        assertThat(bankAccount("REPLACED")).isEqualTo(first);
    }

    @Test
    void anAccountThatAnotherCompanyUsesIsShownToTheAdmin() throws Exception {
        var number = String.valueOf(ThreadLocalRandom.current().nextLong(1_000_000_000L, 9_999_999_999L));
        var other = person("PASSENGER");
        for (var person : List.of(owner, other)) {
            registerCompany(person);
            upload(person, "/api/v1/owner/documents?type=BANK_PROOF", PNG);
            bank(person, number).andExpect(status().isCreated());
        }
        as(admin, get("/api/v1/admin/bank-accounts/" + bankAccount("PENDING"))).andExpect(jsonPath("$.alsoUsedBy", hasItem("Nila Travels")));
    }

    // ---- drivers

    @Test
    void aDriverIsInvitedJoinsAndIsApproved() throws Exception {
        registerCompany(owner);
        var driver = person("PASSENGER");
        as(driver, get("/api/v1/driver/profile")).andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("NOT_A_DRIVER"));
        var id = invite(owner, driver);
        assertThat(SENT.get(driver.phone)).contains("Nila Travels");
        as(owner, get("/api/v1/drivers/" + id)).andExpect(jsonPath("$.joined").value(false)).andExpect(jsonPath("$.canDrive").value(false));

        as(driver, get("/api/v1/driver/profile")).andExpect(jsonPath("$.company").value("Nila Travels")).andExpect(jsonPath("$.joined").value(false));
        upload(driver, "/api/v1/driver/documents?type=PHOTO", PNG).andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("JOIN_FIRST"));
        join(driver).andExpect(status().isOk()).andExpect(jsonPath("$.joined").value(true));
        assertThat(roles(driver)).contains("DRIVER");
        upload(driver, "/api/v1/driver/documents?type=LICENCE_FRONT", PNG).andExpect(jsonPath("$.code").value("EXPIRY_NEEDED"));
        upload(driver, "/api/v1/driver/documents?type=LICENCE_FRONT&expiresOn=" + TODAY.minusDays(1), PNG).andExpect(jsonPath("$.code").value("DOCUMENT_EXPIRED"));
        driverPapers(driver);
        as(driver, post("/api/v1/driver/submit")).andExpect(jsonPath("$.verificationStatus").value("PENDING"));

        decide("drivers", id, "{\"decision\": \"APPROVE\"}").andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("NEW_DOCUMENT"));
        approveDriver(id).andExpect(status().isOk()).andExpect(jsonPath("$.licenceClass").value("D"));
        as(owner, get("/api/v1/drivers/" + id)).andExpect(jsonPath("$.canDrive").value(true));
    }

    @Test
    void anApprovedDriverKeepsDrivingWhileTheNewLicenceIsChecked() throws Exception {
        registerCompany(owner);
        var driver = person("PASSENGER");
        var id = approvedDriver(owner, driver);
        upload(driver, "/api/v1/driver/documents?type=LICENCE_FRONT&expiresOn=" + TODAY.plusYears(8), PNG).andExpect(status().isCreated());
        as(owner, get("/api/v1/drivers/" + id)).andExpect(jsonPath("$.canDrive").value(true));
        decide("drivers", id, "{\"decision\": \"MORE_INFO\", \"message\": \"Blurred\"}").andExpect(jsonPath("$.verificationStatus").value("VERIFIED"));
        as(owner, get("/api/v1/drivers/" + id)).andExpect(jsonPath("$.canDrive").value(true))
                .andExpect(jsonPath("$.licenceExpiresOn").value(TODAY.plusYears(2).toString()));
    }

    @Test
    void aNumberWorksForOneCompanyAtATimeAndLeavingFreesIt() throws Exception {
        registerCompany(owner);
        var other = person("PASSENGER");
        registerCompany(other);
        var driver = person("PASSENGER");
        var id = approvedDriver(owner, driver);
        var body = "{\"fullName\": \"R. Nathan\", \"phone\": \"%s\"}".formatted(driver.phone);
        as(other, post("/api/v1/drivers").content(body)).andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("DRIVER_HAS_COMPANY"));
        as(other, get("/api/v1/drivers/" + id)).andExpect(status().isNotFound());
        as(other, delete("/api/v1/drivers/" + id)).andExpect(status().isNotFound());

        decide("drivers", id, "{\"decision\": \"SUSPEND\", \"message\": \"Accident\"}").andExpect(jsonPath("$.state").value("SUSPENDED"));
        as(owner, get("/api/v1/drivers/" + id)).andExpect(jsonPath("$.canDrive").value(false));
        as(owner, delete("/api/v1/drivers/" + id)).andExpect(status().isConflict());
        decide("drivers", id, "{\"decision\": \"RESTORE\"}").andExpect(jsonPath("$.state").value("AVAILABLE"));
        as(owner, delete("/api/v1/drivers/" + id)).andExpect(status().isNoContent());
        assertThat(roles(driver)).doesNotContain("DRIVER");
        as(other, post("/api/v1/drivers").content(body)).andExpect(status().isCreated());
    }

    @Test
    void daysOffMakeADriverUnavailable() throws Exception {
        registerCompany(owner);
        var id = invite(owner, person("PASSENGER"));
        var leave = "{\"from\": \"%s\", \"to\": \"%s\"}".formatted(TODAY, TODAY.plusDays(2));
        as(owner, post("/api/v1/drivers/" + id + "/availability").content(leave)).andExpect(status().isCreated())
                .andExpect(jsonPath("$.state").value("UNAVAILABLE")).andExpect(jsonPath("$.leave[0].to").value(TODAY.plusDays(2).toString()));
        as(owner, post("/api/v1/drivers/" + id + "/availability").content(leave)).andExpect(status().isConflict());
        var entry = JsonPath.<String>read(as(owner, get("/api/v1/drivers/" + id)).andReturn().getResponse().getContentAsString(), "$.leave[0].id");
        as(owner, delete("/api/v1/drivers/" + id + "/availability/" + entry)).andExpect(jsonPath("$.state").value("AVAILABLE"));
    }

    // ---- vehicles

    @Test
    void aVehicleIsApprovedOnlyWithTheSeatsOfItsRegistration() throws Exception {
        registerCompany(owner);
        var id = vehicle(owner, 14);
        as(owner, get("/api/v1/vehicles/" + id)).andExpect(jsonPath("$.seats", hasSize(14))).andExpect(jsonPath("$.verifiedSeats").doesNotExist())
                .andExpect(jsonPath("$.canTravel").value(false));
        as(owner, post("/api/v1/vehicles/" + id + "/submit")).andExpect(jsonPath("$.code").value("DOCUMENTS_MISSING"));
        vehiclePapers(owner, id);
        as(owner, post("/api/v1/vehicles/" + id + "/submit")).andExpect(jsonPath("$.code").value("PHOTOS_MISSING"));
        photos(owner, id);
        as(owner, post("/api/v1/vehicles/" + id + "/submit")).andExpect(status().isOk()).andExpect(jsonPath("$.verificationStatus").value("PENDING"));

        var papers = waitingPapers("vehicles", id, "$.vehicle.documents");
        decide("vehicles", id, "{\"decision\": \"APPROVE\", \"acceptedDocuments\": [%s]}".formatted(papers)).andExpect(jsonPath("$.code").value("SEATS_NEEDED"));
        // 12 printed with the driver are 11 passengers, so 12 cannot be confirmed.
        decide("vehicles", id, approval(12, true, 12, papers)).andExpect(jsonPath("$.code").value("SEATS_WRONG"));
        decide("vehicles", id, approval(12, true, 11, papers)).andExpect(status().isOk()).andExpect(jsonPath("$.vehicle.verifiedSeats").value(11))
                .andExpect(jsonPath("$.vehicle.documentSeats").value(11)).andExpect(jsonPath("$.vehicle.seats", hasSize(11)))
                .andExpect(jsonPath("$.vehicle.canTravel").value(true)).andExpect(jsonPath("$.history", hasSize(2)));

        var tooMany = "{\"seats\": [" + java.util.stream.IntStream.range(0, 12)
                .mapToObj(i -> "{\"row\": %d, \"column\": %d, \"kind\": \"NORMAL\"}".formatted(2 + i / 4, 1 + i % 4)).collect(Collectors.joining(",")) + "]}";
        as(owner, put("/api/v1/vehicles/" + id + "/seat-layout").content(tooMany)).andExpect(jsonPath("$.code").value("TOO_MANY_SEATS"));
        as(owner, put("/api/v1/vehicles/" + id).content(vehicleInput("PA-1234", 14, true))).andExpect(status().isConflict());
        savePhoto(owner, id, "FRONT").andExpect(status().isConflict());
    }

    @Test
    void aVehicleWithEndedInsuranceCannotTravelUntilTheNewOneIsApproved() throws Exception {
        registerCompany(owner);
        var id = approvedVehicle(owner);
        jdbc.sql("UPDATE vehicle_documents SET expires_on = ? WHERE vehicle_id = ?::uuid AND document_type = 'INSURANCE'").params(TODAY.minusDays(1), id).update();
        as(owner, get("/api/v1/vehicles/" + id)).andExpect(jsonPath("$.canTravel").value(false)).andExpect(jsonPath("$.missingDocuments", hasItem("INSURANCE")));
        upload(owner, "/api/v1/vehicles/" + id + "/documents?type=INSURANCE&expiresOn=" + TODAY.plusYears(1), PNG).andExpect(status().isCreated());
        as(owner, get("/api/v1/vehicles/" + id)).andExpect(jsonPath("$.canTravel").value(false)).andExpect(jsonPath("$.renewal").value(true));
        as(admin, get("/api/v1/admin/vehicles")).andExpect(jsonPath("$[?(@.id == '" + id + "')].renewal").value(true));
        decide("vehicles", id, "{\"decision\": \"APPROVE\", \"acceptedDocuments\": [%s]}".formatted(waitingPapers("vehicles", id, "$.vehicle.documents")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.vehicle.canTravel").value(true));
        decide("vehicles", id, "{\"decision\": \"SUSPEND\", \"message\": \"Unsafe\"}").andExpect(jsonPath("$.vehicle.canTravel").value(false));
        as(owner, delete("/api/v1/vehicles/" + id)).andExpect(status().isForbidden());
    }

    @Test
    void nobodyReachesAVehicleOfAnotherCompany() throws Exception {
        registerCompany(owner);
        var id = vehicle(owner, 14);
        vehiclePapers(owner, id);
        var stranger = person("PASSENGER");
        registerCompany(stranger);
        var driver = invite(owner, person("PASSENGER"));
        var foreignDriver = invite(stranger, person("PASSENGER"));
        for (var request : List.of(
                get("/api/v1/vehicles/" + id), delete("/api/v1/vehicles/" + id), post("/api/v1/vehicles/" + id + "/submit"),
                put("/api/v1/vehicles/" + id).content(vehicleInput("PA-9999", 14, true)),
                get("/api/v1/vehicles/" + id + "/documents/" + UUID.randomUUID()),
                put("/api/v1/vehicles/" + id + "/status").content("{\"status\": \"UNAVAILABLE\"}"),
                post("/api/v1/vehicles/" + id + "/driver-assignments/primary").content("{\"driverId\": \"%s\"}".formatted(driver)))) {
            as(stranger, request).andExpect(status().isNotFound());
        }
        as(owner, post("/api/v1/vehicles/" + id + "/driver-assignments/primary").content("{\"driverId\": \"%s\"}".formatted(foreignDriver)))
                .andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("DRIVER_NOT_FOUND"));
        as(stranger, get("/api/v1/vehicles")).andExpect(jsonPath("$", empty()));
    }

    @Test
    void onePlateIsOneVehicleHoweverItIsWritten() throws Exception {
        registerCompany(owner);
        var number = number();
        as(owner, post("/api/v1/vehicles").content(vehicleInput("wp " + number.replace("-", " ").toLowerCase(), 14, true))).andExpect(status().isCreated())
                .andExpect(jsonPath("$.registrationNumber").value(number));
        var other = person("PASSENGER");
        registerCompany(other);
        as(other, post("/api/v1/vehicles").content(vehicleInput(number, 14, true))).andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("REGISTRATION_IN_USE"));
        as(other, post("/api/v1/vehicles").content(vehicleInput("my van", 14, true))).andExpect(jsonPath("$.code").value("REGISTRATION_NUMBER_WRONG"));
    }

    @Test
    void photosLoseThePlaceWhereTheyWereTaken() throws Exception {
        registerCompany(owner);
        var id = vehicle(owner, 4);
        savePhoto(owner, id, "FRONT").andExpect(status().isOk());
        var saved = as(owner, get("/api/v1/vehicles/" + id + "/images/FRONT")).andExpect(content().contentType("image/jpeg")).andReturn().getResponse()
                .getContentAsByteArray();
        assertThat(new String(saved, StandardCharsets.ISO_8859_1)).contains("JFIF").contains("picture").doesNotContain("Exif");
        mvc.perform(multipart(HttpMethod.PUT, "/api/v1/vehicles/" + id + "/images/FRONT").file(new MockMultipartFile("file", PNG))
                .header("Authorization", "Bearer " + owner.token)).andExpect(jsonPath("$.code").value("PHOTO_TYPE_REFUSED"));
    }

    // ---- who drives

    @Test
    void theMainDriverChangesAndEarlierDriversStayInTheHistory() throws Exception {
        registerCompany(owner);
        var van = vehicle(owner, 14);
        var second = vehicle(owner, 14);
        var one = invite(owner, person("PASSENGER"));
        var two = invite(owner, person("PASSENGER"));
        assign(van, "primary", one).andExpect(status().isOk()).andExpect(jsonPath("$.drivers[0].role").value("PRIMARY"));
        assign(van, "backup", two).andExpect(jsonPath("$.drivers[?(@.current == true)]", hasSize(2)));
        assign(second, "primary", one).andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("DRIVER_HAS_VEHICLE"));
        assign(second, "backup", one).andExpect(status().isOk());

        assign(van, "primary", two).andExpect(jsonPath("$.drivers[?(@.current == true)].driverId", containsInAnyOrder(two)))
                .andExpect(jsonPath("$.drivers", hasSize(3)));
        as(owner, delete("/api/v1/drivers/" + two)).andExpect(status().isNoContent());
        as(owner, get("/api/v1/vehicles/" + van)).andExpect(jsonPath("$.drivers[?(@.current == true)]", empty())).andExpect(jsonPath("$.drivers", hasSize(3)));
        assertThat(jdbc.sql("SELECT count(*) FROM audit_logs WHERE entity_id = ?::uuid AND action = 'ASSIGN_DRIVER'").param(van).query(Integer.class).single())
                .isEqualTo(3);
    }

    @Test
    void aSuspendedDriverGetsNoVehicle() throws Exception {
        registerCompany(owner);
        var driver = approvedDriver(owner, person("PASSENGER"));
        decide("drivers", driver, "{\"decision\": \"SUSPEND\", \"message\": \"Accident\"}").andExpect(status().isOk());
        assign(vehicle(owner, 14), "primary", driver).andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("DRIVER_NOT_AVAILABLE"));
    }

    @Test
    void oneDriverGivenToTwentyVansAtOnceGetsOne() throws Exception {
        registerCompany(owner);
        var driver = invite(owner, person("PASSENGER"));
        var vans = new java.util.ArrayList<String>();
        for (int i = 0; i < 20; i++) {
            vans.add(vehicle(owner, 4));
        }
        try (var pool = Executors.newFixedThreadPool(20)) {
            var answers = pool.invokeAll(vans.stream().map(van -> (Callable<Integer>) () -> assign(van, "primary", driver).andReturn().getResponse().getStatus()).toList());
            var codes = new java.util.ArrayList<Integer>();
            for (var answer : answers) {
                codes.add(answer.get());
            }
            assertThat(codes.stream().filter(code -> code == 200)).hasSize(1);
            assertThat(codes.stream().filter(code -> code == 409)).hasSize(19);
        }
    }

    // ---- car sharing

    @Test
    void aCarOwnerAndACarAreApprovedForCarSharing() throws Exception {
        as(owner, get(CAR_OWNER)).andExpect(status().isOk()).andExpect(jsonPath("$.status").value("DRAFT")).andExpect(jsonPath("$.cars", empty()));
        as(owner, post("/api/v1/owner").content(CAR_OWNER_DETAILS)).andExpect(status().isCreated())
                .andExpect(jsonPath("$.carSharingOnly").value(true)).andExpect(jsonPath("$.missing", containsInAnyOrder("IDENTITY_FRONT", "IDENTITY_BACK")));
        as(owner, post(CAR_OWNER + "/submit")).andExpect(status().isUnprocessableContent()).andExpect(jsonPath("$.code").value("REGISTRATION_INCOMPLETE"));
        as(owner, put("/api/v1/car-sharing/emergency-contact").content("{\"phone\": \"0771234567\"}")).andExpect(status().isBadRequest());
        as(owner, put("/api/v1/car-sharing/emergency-contact").content("{\"phone\": \"+94771234567\"}"))
                .andExpect(jsonPath("$.emergencyPhone").value("+94771234567"));
        for (var type : List.of("IDENTITY_FRONT", "IDENTITY_BACK", "BANK_PROOF")) {
            upload(owner, "/api/v1/owner/documents?type=" + type, PNG).andExpect(status().isCreated());
        }
        as(owner, post("/api/v1/owner/submit")).andExpect(status().isOk());
        bank(owner, "1234567890").andExpect(status().isCreated());
        as(owner, post(CAR_OWNER + "/submit")).andExpect(status().isUnprocessableContent());
        var driver = invite(owner, owner);
        join(owner);
        driverPapers(owner);
        as(owner, post("/api/v1/driver/submit")).andExpect(status().isOk());
        as(owner, post(CAR_OWNER + "/submit")).andExpect(status().isOk()).andExpect(jsonPath("$.status").value("PENDING"));
        as(owner, post(CAR_OWNER + "/submit")).andExpect(status().isConflict());

        var id = companyId(owner);
        as(admin, get("/api/v1/admin/car-sharing/owners")).andExpect(jsonPath("$[*].id", hasItem(id)));
        decide("car-sharing/owners", id, APPROVE).andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("PAPERS_NOT_CHECKED"));
        decide("owners", id, APPROVE).andExpect(status().isOk());
        approveDriver(driver).andExpect(status().isOk());
        decide("car-sharing/owners", id, APPROVE).andExpect(status().isConflict());
        decide("bank-accounts", bankAccount("PENDING"), "{\"approved\": true}").andExpect(status().isOk());
        decide("car-sharing/owners", id, APPROVE).andExpect(status().isOk()).andExpect(jsonPath("$.status").value("VERIFIED"))
                .andExpect(jsonPath("$.licenceStatus").value("VERIFIED")).andExpect(jsonPath("$.history", hasSize(2)));

        var car = vehicle(owner, 4);
        var submitCar = "/api/v1/car-sharing/cars/" + car + "/submit";
        as(owner, post(submitCar)).andExpect(status().isUnprocessableContent());
        vehiclePapers(owner, car);
        photos(owner, car);
        as(owner, post("/api/v1/vehicles/" + car + "/submit")).andExpect(status().isOk());
        as(owner, post(submitCar)).andExpect(jsonPath("$.cars[0].status").value("PENDING"));
        decide("car-sharing/cars", car, seats(3)).andExpect(jsonPath("$.code").value("PAPERS_NOT_CHECKED"));
        decide("vehicles", car, approval(5, true, 4, waitingPapers("vehicles", car, "$.vehicle.documents"))).andExpect(status().isOk());
        decide("car-sharing/cars", car, APPROVE).andExpect(jsonPath("$.code").value("SEATS_NEEDED"));
        decide("car-sharing/cars", car, seats(5)).andExpect(jsonPath("$.code").value("SEATS_WRONG"));
        decide("car-sharing/cars", car, seats(3)).andExpect(status().isOk()).andExpect(jsonPath("$.maxSharedSeats").value(3));
        as(owner, get(CAR_OWNER)).andExpect(jsonPath("$.status").value("VERIFIED")).andExpect(jsonPath("$.cars[0].maxSharedSeats").value(3));

        decide("car-sharing/cars", car, "{\"decision\": \"SUSPEND\"}").andExpect(jsonPath("$.code").value("MESSAGE_NEEDED"));
        decide("car-sharing/cars", car, "{\"decision\": \"SUSPEND\", \"message\": \"Complaint\"}").andExpect(jsonPath("$.status").value("SUSPENDED"));
        as(owner, get(CAR_OWNER)).andExpect(jsonPath("$.cars[0].message").value("Complaint"));
        as(owner, post(submitCar)).andExpect(status().isConflict());
        decide("car-sharing/cars", car, "{\"decision\": \"RESTORE\"}").andExpect(jsonPath("$.status").value("VERIFIED"));
        assertThat(jdbc.sql("SELECT action FROM audit_logs WHERE entity_id = ?::uuid AND entity_type = 'SHARED_CAR'").param(car).query(String.class).list())
                .containsExactlyInAnyOrder("SUBMIT", "APPROVE", "SUSPEND", "RESTORE");
    }

    @Test
    void nobodySharesTheCarOfAnotherPersonOrChecksTheirOwn() throws Exception {
        registerCompany(owner);
        var car = vehicle(owner, 4);
        vehiclePapers(owner, car);
        photos(owner, car);
        as(owner, post("/api/v1/vehicles/" + car + "/submit")).andExpect(status().isOk());
        var stranger = person("PASSENGER");
        as(stranger, post("/api/v1/car-sharing/cars/" + car + "/submit")).andExpect(status().isNotFound());
        registerCompany(stranger);
        as(stranger, post("/api/v1/car-sharing/cars/" + car + "/submit")).andExpect(status().isNotFound());
        as(owner, get("/api/v1/admin/car-sharing/cars")).andExpect(status().isForbidden());
        mvc.perform(get(CAR_OWNER)).andExpect(status().isUnauthorized());

        registerCompany(admin);
        var own = vehicle(admin, 4);
        vehiclePapers(admin, own);
        photos(admin, own);
        as(admin, post("/api/v1/vehicles/" + own + "/submit")).andExpect(status().isOk());
        as(admin, post("/api/v1/car-sharing/cars/" + own + "/submit")).andExpect(status().isOk());
        decide("car-sharing/cars", own, seats(3)).andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("OWN_CHECK"));
    }

    @Test
    void anOwnerAsksForAModelThatIsNotInTheList() throws Exception {
        var url = "/api/v1/car-sharing/model-requests";
        as(owner, post(url).content("{\"model\": \" \"}")).andExpect(status().isBadRequest());
        for (int i = 0; i < 3; i++) {
            as(owner, post(url).content("{\"model\": \"Toyota Aqua\"}")).andExpect(status().isCreated()).andExpect(jsonPath("$[0].status").value("OPEN"));
        }
        as(owner, post(url).content("{\"model\": \"Toyota Aqua\"}")).andExpect(status().isTooManyRequests());
        as(person("PASSENGER"), get(url)).andExpect(jsonPath("$", empty()));
        as(owner, get("/api/v1/admin/car-sharing/model-requests")).andExpect(status().isForbidden());
        var id = JsonPath.<String>read(as(owner, get(url)).andReturn().getResponse().getContentAsString(), "$[0].id");
        as(admin, get("/api/v1/admin/car-sharing/model-requests")).andExpect(jsonPath("$[*].id", hasItem(id)));
        decide("car-sharing/model-requests", id, "{\"added\": true}").andExpect(jsonPath("$[*].id", not(hasItem(id))));
        decide("car-sharing/model-requests", id, "{\"added\": false}").andExpect(status().isConflict());
        as(owner, get(url)).andExpect(jsonPath("$[?(@.id == '" + id + "')].status").value("ADDED"));
    }

    @Test
    void anApprovedCarOwnerAddsAnAddressToOfferVans() throws Exception {
        as(owner, post("/api/v1/owner").content(CAR_OWNER_DETAILS)).andExpect(status().isCreated());
        upload(owner, "/api/v1/owner/documents?type=IDENTITY_FRONT", PNG);
        upload(owner, "/api/v1/owner/documents?type=IDENTITY_BACK", PNG);
        as(owner, post("/api/v1/owner/submit")).andExpect(status().isOk());
        decide("owners", companyId(owner), APPROVE).andExpect(status().isOk());
        as(owner, put("/api/v1/owner").content(CAR_OWNER_DETAILS)).andExpect(status().isConflict());
        as(owner, put("/api/v1/owner").content(CAR_OWNER_DETAILS.replace("true", "false"))).andExpect(jsonPath("$.code").value("ADDRESS_NEEDED"));
        as(owner, put("/api/v1/owner").content(COMPANY)).andExpect(status().isOk()).andExpect(jsonPath("$.status").value("DRAFT"))
                .andExpect(jsonPath("$.carSharingOnly").value(false))
                .andExpect(jsonPath("$.missing", containsInAnyOrder("ADDRESS_PROOF", "BUSINESS_REGISTRATION")));
    }

    @Test
    void theDashboardCountsWhatWaits() throws Exception {
        registerCompany(owner);
        companyPapers(owner);
        var before = waitingCompanies();
        as(owner, post("/api/v1/owner/submit"));
        assertThat(waitingCompanies()).isEqualTo(before + 1);
        as(owner, get("/api/v1/admin/dashboard")).andExpect(status().isForbidden());
    }

    // ---- helpers

    private static final String COMPANY = """
            {"type": "BUSINESS", "fullName": "Sivan Kumar", "businessName": "Nila Travels", "businessRegistrationNumber": "PV 0000",
             "identityNumber": "199012345678", "address": "1 Temple Road", "town": "Jaffna"}""";

    private static final String CAR_OWNER = "/api/v1/car-sharing/owner";
    private static final String CAR_OWNER_DETAILS = """
            {"type": "INDIVIDUAL", "fullName": "Sivan Kumar", "identityNumber": "199012345678", "carSharingOnly": true}""";
    private static final String APPROVE = "{\"decision\": \"APPROVE\"}";

    private static String seats(int number) {
        return "{\"decision\": \"APPROVE\", \"maxSharedSeats\": %d}".formatted(number);
    }

    private Person person(String role) {
        var phone = "+947" + ThreadLocalRandom.current().nextInt(10_000_000, 99_999_999);
        var id = jdbc.sql("INSERT INTO users (full_name, phone, locale) VALUES ('Test Person', ?, 'en') RETURNING id").param(phone).query(UUID.class).single();
        jdbc.sql("INSERT INTO user_roles (user_id, role_code) VALUES (?, ?)").params(id, role).update();
        return new Person(id, phone, tokens.issue(id, List.of(role)));
    }

    private ResultActions as(Person person, MockHttpServletRequestBuilder request) throws Exception {
        return mvc.perform(request.header("Authorization", "Bearer " + person.token).contentType(MediaType.APPLICATION_JSON));
    }

    private ResultActions upload(Person person, String url, byte[] file) throws Exception {
        return mvc.perform(multipart(url).file(new MockMultipartFile("file", "x.png", "image/png", file)).header("Authorization", "Bearer " + person.token));
    }

    private ResultActions decide(String what, String id, String body) throws Exception {
        return as(admin, post("/api/v1/admin/%s/%s/decision".formatted(what, id)).content(body));
    }

    private List<String> roles(Person person) {
        return jdbc.sql("SELECT role_code FROM user_roles WHERE user_id = ?").param(person.id).query(String.class).list();
    }

    private ResultActions registerCompany(Person person) throws Exception {
        return as(person, post("/api/v1/owner").content(COMPANY));
    }

    private void companyPapers(Person person) throws Exception {
        for (var type : List.of("IDENTITY_FRONT", "IDENTITY_BACK", "ADDRESS_PROOF", "BUSINESS_REGISTRATION")) {
            upload(person, "/api/v1/owner/documents?type=" + type, PNG).andExpect(status().isCreated());
        }
    }

    private String approvedCompany(Person person) throws Exception {
        registerCompany(person);
        companyPapers(person);
        as(person, post("/api/v1/owner/submit")).andExpect(status().isOk());
        decide("owners", companyId(person), "{\"decision\": \"APPROVE\"}").andExpect(status().isOk());
        return companyId(person);
    }

    private String companyId(Person person) {
        return jdbc.sql("SELECT id::text FROM owners WHERE user_id = ?").param(person.id).query(String.class).single();
    }

    private ResultActions bank(Person person, String number) throws Exception {
        return as(person, post("/api/v1/owner/bank-accounts").content("""
                {"bankCode": "7010", "branchCode": "012", "branchName": "Jaffna", "accountNumber": "%s", "holderName": "Sivan Kumar"}""".formatted(number)));
    }

    private String bankAccount(String status) {
        return jdbc.sql("SELECT id::text FROM owner_bank_accounts WHERE owner_id = ?::uuid AND status = ?").params(companyId(owner), status)
                .query(String.class).single();
    }

    private String invite(Person company, Person driver) throws Exception {
        var answer = as(company, post("/api/v1/drivers").content("{\"fullName\": \"R. Nathan\", \"phone\": \"%s\"}".formatted(driver.phone)))
                .andExpect(status().isCreated()).andReturn().getResponse().getContentAsString();
        return JsonPath.read(answer, "$.id");
    }

    private ResultActions join(Person driver) throws Exception {
        return as(driver, put("/api/v1/driver/profile")
                .content("{\"fullName\": \"R. Nathan\", \"licenceNumber\": \"B%d\"}".formatted(ThreadLocalRandom.current().nextInt(1_000_000, 99_999_999))));
    }

    private void driverPapers(Person driver) throws Exception {
        upload(driver, "/api/v1/driver/documents?type=LICENCE_FRONT&expiresOn=" + TODAY.plusYears(2), PNG).andExpect(status().isCreated());
        upload(driver, "/api/v1/driver/documents?type=LICENCE_BACK", PNG).andExpect(status().isCreated());
        upload(driver, "/api/v1/driver/documents?type=PHOTO", PNG).andExpect(status().isCreated());
    }

    private String approvedDriver(Person company, Person driver) throws Exception {
        var id = invite(company, driver);
        join(driver);
        driverPapers(driver);
        as(driver, post("/api/v1/driver/submit")).andExpect(status().isOk());
        approveDriver(id).andExpect(status().isOk());
        return id;
    }

    private ResultActions approveDriver(String id) throws Exception {
        return decide("drivers", id, "{\"decision\": \"APPROVE\", \"licenceClass\": \"D\", \"licenceExpiresOn\": \"%s\", \"acceptedDocuments\": [%s]}"
                .formatted(TODAY.plusYears(2), waitingPapers("drivers", id, "$.documents")));
    }

    private String waitingPapers(String what, String id, String path) throws Exception {
        var check = as(admin, get("/api/v1/admin/" + what + "/" + id)).andReturn().getResponse().getContentAsString();
        return JsonPath.<List<String>>read(check, path + "[?(@.status == 'PENDING')].id").stream().map(paper -> "\"" + paper + "\"").collect(Collectors.joining(","));
    }

    private static String number() {
        var random = ThreadLocalRandom.current();
        return "%c%c%c-%04d".formatted(random.nextInt('A', 'Z' + 1), random.nextInt('A', 'O'), random.nextInt('A', 'Z' + 1), random.nextInt(10_000));
    }

    private String vehicleInput(String number, int seats, boolean ac) {
        var variant = jdbc.sql("SELECT id::text FROM vehicle_variants WHERE active LIMIT 1").query(String.class).single();
        return """
                {"variantId": "%s", "registrationNumber": "%s", "manufactureYear": 2014, "passengerSeats": %d, "airConditioned": %s, "features": {}}"""
                .formatted(variant, number, seats, ac);
    }

    private ResultActions addVehicle(Person person, int seats) throws Exception {
        return as(person, post("/api/v1/vehicles").content(vehicleInput(number(), seats, true)));
    }

    private String vehicle(Person person, int seats) throws Exception {
        return JsonPath.read(addVehicle(person, seats).andExpect(status().isCreated()).andReturn().getResponse().getContentAsString(), "$.id");
    }

    private void vehiclePapers(Person person, String id) throws Exception {
        var url = "/api/v1/vehicles/" + id + "/documents?type=";
        upload(person, url + "REGISTRATION", PNG).andExpect(status().isCreated());
        upload(person, url + "INSURANCE&expiresOn=" + TODAY.plusMonths(6), PNG).andExpect(status().isCreated());
        upload(person, url + "REVENUE_LICENCE&expiresOn=" + TODAY.plusMonths(6), PNG).andExpect(status().isCreated());
    }

    private void photos(Person person, String id) throws Exception {
        for (var view : List.of("FRONT", "BACK", "LEFT", "RIGHT", "INSIDE_FRONT", "INSIDE_SEATS")) {
            savePhoto(person, id, view).andExpect(status().isOk());
        }
    }

    private ResultActions savePhoto(Person person, String id, String view) throws Exception {
        return mvc.perform(multipart(HttpMethod.PUT, "/api/v1/vehicles/" + id + "/images/" + view).file(new MockMultipartFile("file", jpeg()))
                .header("Authorization", "Bearer " + person.token));
    }

    private String approvedVehicle(Person person) throws Exception {
        var id = vehicle(person, 14);
        vehiclePapers(person, id);
        photos(person, id);
        as(person, post("/api/v1/vehicles/" + id + "/submit")).andExpect(status().isOk());
        decide("vehicles", id, approval(14, false, 14, waitingPapers("vehicles", id, "$.vehicle.documents"))).andExpect(status().isOk());
        return id;
    }

    private static String approval(int printed, boolean withDriver, int verified, String papers) {
        return "{\"decision\": \"APPROVE\", \"printedSeats\": %d, \"printedNumberCountsDriver\": %s, \"verifiedSeats\": %d, \"acceptedDocuments\": [%s]}"
                .formatted(printed, withDriver, verified, papers);
    }

    private ResultActions assign(String van, String role, String driver) throws Exception {
        return as(owner, post("/api/v1/vehicles/" + van + "/driver-assignments/" + role).content("{\"driverId\": \"%s\"}".formatted(driver)));
    }

    private int waitingCompanies() throws Exception {
        return JsonPath.read(as(admin, get("/api/v1/admin/dashboard")).andExpect(status().isOk()).andReturn().getResponse().getContentAsString(), "$.companies.count");
    }

    /** The parts of a photo from a phone: a header, the camera data with the place, and the picture. */
    private static byte[] jpeg() {
        var out = new ByteArrayOutputStream();
        out.writeBytes(new byte[] {(byte) 0xFF, (byte) 0xD8});
        part(out, 0xE0, "JFIF");
        part(out, 0xE1, "Exif GPS 9.66 80.02");
        out.writeBytes(new byte[] {(byte) 0xFF, (byte) 0xDA, 0, 2});
        out.writeBytes("picture".getBytes(StandardCharsets.US_ASCII));
        return out.toByteArray();
    }

    private static void part(ByteArrayOutputStream out, int marker, String text) {
        out.writeBytes(new byte[] {(byte) 0xFF, (byte) marker, 0, (byte) (text.length() + 2)});
        out.writeBytes(text.getBytes(StandardCharsets.US_ASCII));
    }
}
