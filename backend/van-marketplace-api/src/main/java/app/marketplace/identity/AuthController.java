package app.marketplace.identity;

import app.marketplace.common.error.ApiException;
import app.marketplace.common.security.AccessTokens;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.media.Schema;
import io.swagger.v3.oas.annotations.responses.ApiResponse;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.time.Duration;
import java.time.Instant;
import java.util.Locale;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseCookie;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.util.WebUtils;

/**
 * Websites get the refresh token in a cookie that scripts cannot read, one per website. Mobile apps get it in the
 * answer and keep it in the phone's secure storage.
 */
@RestController
@RequestMapping("/api/v1/auth")
@Tag(name = "Login")
class AuthController {

    private static final String PHONE = "\\+947[0-9]{8}";
    private static final String LOCALE = "en|ta|si";

    enum App {
        PASSENGER_WEB, OWNER_WEB, ADMIN_WEB, MOBILE;

        String cookie() {
            return "session_" + name().toLowerCase(Locale.ROOT);
        }
    }

    private static final Logger log = LoggerFactory.getLogger(AuthController.class);

    private final SmsLogin smsLogin;
    private final StaffLogin staffLogin;
    private final StaffAccounts staff;
    private final Sessions sessions;
    private final RateLimiter limits;
    private final int codesPerDay;

    AuthController(
            SmsLogin smsLogin, StaffLogin staffLogin, StaffAccounts staff, Sessions sessions, RateLimiter limits,
            @Value("${marketplace.sms.login-codes-per-day}") int codesPerDay) {
        this.smsLogin = smsLogin;
        this.staffLogin = staffLogin;
        this.staff = staff;
        this.sessions = sessions;
        this.limits = limits;
        this.codesPerDay = codesPerDay;
    }

    @PostMapping("/otp/request")
    @ResponseStatus(HttpStatus.ACCEPTED)
    @Operation(operationId = "requestLoginCode", summary = "Send a 6-digit code by SMS")
    CodeSent requestCode(@Valid @RequestBody CodeRequest input, HttpServletRequest request) {
        var address = request.getRemoteAddr();
        var here = input.phone() + " " + address;
        // Thousands of mobile users can share one address, so its limit is high. A person is limited at their own
        // address first. A stranger elsewhere then cannot use up all codes of that number.
        limits.hit("sms-address", address, 200, Duration.ofHours(1));
        limits.hit("sms-minute", here, 1, SmsLogin.RESEND_AFTER);
        limits.hit("sms-hour", here, 5, Duration.ofHours(1));
        limits.hit("sms-day", here, 10, Duration.ofDays(1));
        limits.hit("sms-day-all", input.phone(), 30, Duration.ofDays(1));
        countForToday();
        smsLogin.request(input.phone(), input.locale());
        return new CodeSent(SmsLogin.RESEND_AFTER.toSeconds(), SmsLogin.VALID_FOR.toSeconds());
    }

    /** Every message costs money. Somebody with many addresses must not be able to use up the whole SMS account. */
    private void countForToday() {
        try {
            limits.hit("sms-total", "all", codesPerDay, Duration.ofDays(1));
        } catch (ApiException e) {
            log.error("The limit of {} login codes in one day is reached. Nobody gets a code now. See LOGIN_CODES_PER_DAY.", codesPerDay);
            throw new ApiException(HttpStatus.SERVICE_UNAVAILABLE, "SMS_NOT_AVAILABLE", "Text messages cannot be sent now.");
        }
    }

    @PostMapping("/otp/verify")
    @Operation(operationId = "verifyLoginCode", summary = "Log in with the SMS code. A new number gets an account")
    ResponseEntity<LoginResult> verifyCode(
            @RequestHeader("X-App") App app, @Valid @RequestBody CodeCheck input, HttpServletRequest request) {
        limits.hit("code-address", request.getRemoteAddr(), 600, Duration.ofHours(1));
        return answer(app, smsLogin.verify(input.phone(), input.code(), input.locale()));
    }

    @PostMapping("/login")
    @Operation(
            operationId = "loginStaff",
            summary = "Log in as staff",
            description = "Send email and password first. The answer asks for a code, or gives the secret to set up an authenticator app. Then send all three.")
    ResponseEntity<LoginResult> login(
            @RequestHeader("X-App") App app, @Valid @RequestBody StaffLoginRequest input, HttpServletRequest request) {
        var email = input.email().toLowerCase(Locale.ROOT);
        limits.hit("staff-address", request.getRemoteAddr(), 50, Duration.ofMinutes(15));
        limits.hit("staff-email", email, 10, Duration.ofMinutes(15));
        var result = staffLogin.login(email, input.password(), input.code());
        if (result.needsCode()) {
            var next = result.setupSecret() == null ? NextStep.ENTER_CODE : NextStep.SET_UP_AUTHENTICATOR;
            return ResponseEntity.ok().header(HttpHeaders.CACHE_CONTROL, "no-store")
                    .body(new LoginResult(next, null, null, null, result.setupSecret(), result.setupUri()));
        }
        limits.reset("staff-email", email);
        return answer(app, result.session());
    }

    @PostMapping("/invitation")
    @Operation(operationId = "acceptStaffInvitation", summary = "Choose a password with the link that an admin gave. The link works once")
    InvitationAccepted accept(@Valid @RequestBody InvitationAnswer input, HttpServletRequest request) {
        limits.hit("staff-address", request.getRemoteAddr(), 50, Duration.ofMinutes(15));
        return new InvitationAccepted(staff.accept(input.token(), input.password()));
    }

    @PostMapping("/refresh")
    @Operation(operationId = "refreshSession", summary = "Get a new access token. The refresh token is replaced each time")
    ResponseEntity<LoginResult> refresh(
            @RequestHeader("X-App") App app, @RequestBody(required = false) RefreshRequest input, HttpServletRequest request) {
        var token = token(app, input, request);
        if (token == null) {
            throw new ApiException(HttpStatus.UNAUTHORIZED, "SESSION_ENDED", "Please log in again.");
        }
        return answer(app, sessions.refresh(token));
    }

    @PostMapping("/logout")
    @Operation(operationId = "logout", summary = "End this session on the server")
    @ApiResponse(responseCode = "204", description = "Logged out")
    ResponseEntity<Void> logout(
            @RequestHeader("X-App") App app, @RequestBody(required = false) RefreshRequest input, HttpServletRequest request) {
        var token = token(app, input, request);
        if (token != null) {
            sessions.end(token);
        }
        var response = ResponseEntity.noContent();
        return (app == App.MOBILE ? response : response.header(HttpHeaders.SET_COOKIE, cookie(app, "", Duration.ZERO))).build();
    }

    private static String token(App app, RefreshRequest input, HttpServletRequest request) {
        if (app == App.MOBILE) {
            return input == null ? null : input.refreshToken();
        }
        var cookie = WebUtils.getCookie(request, app.cookie());
        return cookie == null ? null : cookie.getValue();
    }

    private static ResponseEntity<LoginResult> answer(App app, Sessions.Session session) {
        var response = ResponseEntity.ok().header(HttpHeaders.CACHE_CONTROL, "no-store");
        if (app != App.MOBILE) {
            var age = Duration.between(Instant.now(), session.refreshExpiresAt());
            response.header(HttpHeaders.SET_COOKIE, cookie(app, session.refreshToken(), age));
        }
        return response.body(new LoginResult(
                NextStep.DONE, session.accessToken(), AccessTokens.LIFETIME.toSeconds(),
                app == App.MOBILE ? session.refreshToken() : null, null, null));
    }

    private static String cookie(App app, String value, Duration age) {
        return ResponseCookie.from(app.cookie(), value)
                .httpOnly(true).secure(true).sameSite("Strict").path("/api/v1/auth").maxAge(age).build().toString();
    }

    @Schema(name = "LoginCodeRequest")
    record CodeRequest(
            @Schema(example = "+94771234567") @NotNull @Pattern(regexp = PHONE) String phone,
            @NotNull @Pattern(regexp = LOCALE) String locale) {}

    @Schema(name = "LoginCodeSent")
    record CodeSent(@NotNull Long resendAfterSeconds, @NotNull Long validForSeconds) {}

    @Schema(name = "LoginCodeCheck")
    record CodeCheck(
            @NotNull @Pattern(regexp = PHONE) String phone, @NotNull @Pattern(regexp = "[0-9]{6}") String code,
            @Schema(description = "Language of a new account") @NotNull @Pattern(regexp = LOCALE) String locale) {}

    @Schema(name = "StaffLoginRequest")
    record StaffLoginRequest(
            @NotBlank @Email @Size(max = 200) String email, @NotBlank @Size(max = 72) String password,
            @Pattern(regexp = "[0-9]{6}") String code) {}

    @Schema(name = "StaffInvitationAnswer")
    record InvitationAnswer(
            @NotBlank @Size(max = 100) String token, @Schema(description = "At least 12 characters") @NotBlank @Size(max = 72) String password) {}

    @Schema(name = "StaffInvitationAccepted")
    record InvitationAccepted(@Schema(description = "To log in with") @NotNull String email) {}

    @Schema(name = "RefreshRequest", description = "Only mobile apps send it")
    record RefreshRequest(@Size(max = 100) String refreshToken) {}

    enum NextStep { DONE, ENTER_CODE, SET_UP_AUTHENTICATOR }

    @Schema(name = "LoginResult")
    record LoginResult(
            @NotNull NextStep next, String accessToken, Long expiresInSeconds,
            @Schema(description = "Only for mobile apps") String refreshToken, String setupSecret, String setupUri) {}
}
