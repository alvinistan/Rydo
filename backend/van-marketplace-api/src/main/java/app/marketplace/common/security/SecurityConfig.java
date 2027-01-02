package app.marketplace.common.security;

import app.marketplace.common.config.MarketplaceProperties;
import app.marketplace.common.error.Problems;
import app.marketplace.common.web.RequestIdFilter;
import jakarta.servlet.http.HttpServletResponse;
import java.io.IOException;
import java.time.Duration;
import java.util.List;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.HttpMethod;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.oauth2.server.resource.web.authentication.BearerTokenAuthenticationFilter;
import org.springframework.security.web.SecurityFilterChain;
import org.springframework.web.cors.CorsConfiguration;
import org.springframework.web.cors.CorsConfigurationSource;
import org.springframework.web.cors.UrlBasedCorsConfigurationSource;
import tools.jackson.databind.json.JsonMapper;

/**
 * Closed by default: a new endpoint answers nobody until it is opened here. Callers prove who they are with a
 * signed token, which the identity module hands out.
 */
@Configuration
class SecurityConfig {

    private static final String[] PUBLIC_GET = {
        "/api/v1/config",
        "/api/v1/openapi.json",
        "/api/v1/docs/**",
        "/api/v1/vehicle-catalogue/**",
        "/api/v1/places/**",
        "/api/v1/routes/travel",
        "/api/v1/trips/search",
        "/api/v1/trips/*/offer",
        "/api/v1/car-sharing/status",
        "/api/v1/car-sharing/trips",
        "/api/v1/car-sharing/trip-days",
        "/api/v1/car-sharing/trips/*",
        "/api/v1/trips/*/reviews",
        "/api/v1/car-sharing/trips/*/owner",
        "/api/v1/car-sharing/trips/*/photos/*",
        // Asks for a ticket as its first message.
        "/api/v1/live",
        "/actuator/health",
        "/actuator/health/liveness",
        "/actuator/health/readiness",
    };

    /** Each of these finds the caller's own company or driver account in the database, and nothing else. */
    private static final String[] LOGGED_IN = {
        "/api/v1/me",
        "/api/v1/me/nic",
        "/api/v1/notifications",
        "/api/v1/notifications/**",
        "/api/v1/help",
        "/api/v1/help/**",
        "/api/v1/owner/**",
        "/api/v1/drivers/**",
        "/api/v1/driver/**",
        "/api/v1/vehicles/**",
        "/api/v1/trips",
        "/api/v1/trips/**",
        "/api/v1/bookings",
        "/api/v1/bookings/**",
        "/api/v1/ticket-holds",
        "/api/v1/ticket-holds/**",
        "/api/v1/payments/**",
        "/api/v1/private-hires/**",
        "/api/v1/additional-charges/**",
        "/api/v1/scheduled-services",
        "/api/v1/scheduled-services/**",
        "/api/v1/car-sharing/owner/**",
        "/api/v1/car-sharing/bookings",
        "/api/v1/car-sharing/bookings/**",
        "/api/v1/car-sharing/blocks",
        "/api/v1/car-sharing/blocks/*",
        "/api/v1/car-sharing/cars/**",
        "/api/v1/car-sharing/emergency-contact",
        "/api/v1/car-sharing/model-requests",
        "/api/v1/car-sharing/trips/*/owner-photo",
        "/api/v1/car-sharing/trips/*/place-requests",
    };

    private static final String[] PUBLIC_POST = {
        "/api/v1/auth/otp/request",
        "/api/v1/auth/otp/verify",
        "/api/v1/auth/login",
        // Checked by the secret in the link.
        "/api/v1/auth/invitation",
        "/api/v1/auth/refresh",
        "/api/v1/auth/logout",
        // Checked by the secret in the link.
        "/api/v1/tracking/shared",
        "/api/v1/car-sharing/shared-trip",
        // Checked by the signature of the provider.
        "/api/v1/payments/webhooks/*",
    };

    @Bean
    SecurityFilterChain api(
            HttpSecurity http, JsonMapper json, AccountStatus accounts, @Value("${marketplace.limits.person-per-minute}") int person,
            @Value("${marketplace.limits.address-per-minute}") int address) throws Exception {
        var limit = new RequestLimit(person, address, response -> write(
                json, response, HttpStatus.TOO_MANY_REQUESTS, "TOO_MANY_ATTEMPTS", "Too many requests. Please wait a minute and try again."));
        return http.authorizeHttpRequests(requests -> requests
                        .requestMatchers(HttpMethod.GET, PUBLIC_GET).permitAll()
                        .requestMatchers(HttpMethod.POST, PUBLIC_POST).permitAll()
                        .requestMatchers(LOGGED_IN).authenticated()
                        .requestMatchers("/api/v1/admin/**").hasRole("ADMIN")
                        .anyRequest().denyAll())
                .oauth2ResourceServer(tokens -> tokens
                        .jwt(jwt -> jwt.jwtAuthenticationConverter(AccessTokens.roles(accounts)))
                        .authenticationEntryPoint((request, response, e) -> write(
                                json, response, HttpStatus.UNAUTHORIZED, "UNAUTHENTICATED", "Please log in.")))
                .addFilterAfter(limit, BearerTokenAuthenticationFilter.class)
                // Access tokens travel in a header. Only refresh and logout read a cookie; it is SameSite=Strict, and
                // both also need the X-App header, which other websites cannot send.
                .csrf(csrf -> csrf.disable())
                .cors(cors -> {})
                .sessionManagement(session -> session.sessionCreationPolicy(SessionCreationPolicy.STATELESS))
                .httpBasic(basic -> basic.disable())
                .formLogin(form -> form.disable())
                .logout(logout -> logout.disable())
                .exceptionHandling(errors -> errors
                        .authenticationEntryPoint((request, response, e) -> write(
                                json, response, HttpStatus.UNAUTHORIZED, "UNAUTHENTICATED", "Please log in."))
                        .accessDeniedHandler((request, response, e) -> write(
                                json, response, HttpStatus.FORBIDDEN, "FORBIDDEN", "You do not have access to this.")))
                .build();
    }

    @Bean
    CorsConfigurationSource corsConfigurationSource(MarketplaceProperties properties) {
        var cors = new CorsConfiguration();
        cors.setAllowedOrigins(properties.allowedOrigins());
        cors.setAllowedMethods(List.of("GET", "POST", "PUT", "PATCH", "DELETE"));
        cors.setAllowedHeaders(List.of("Authorization", "Content-Type", "Idempotency-Key", "X-App", RequestIdFilter.HEADER));
        cors.setExposedHeaders(List.of(RequestIdFilter.HEADER));
        cors.setAllowCredentials(true);
        cors.setMaxAge(Duration.ofHours(1));
        var source = new UrlBasedCorsConfigurationSource();
        source.registerCorsConfiguration("/**", cors);
        return source;
    }

    private static void write(
            JsonMapper json, HttpServletResponse response, HttpStatus status, String code, String detail)
            throws IOException {
        response.setStatus(status.value());
        response.setContentType(MediaType.APPLICATION_PROBLEM_JSON_VALUE);
        json.writeValue(response.getOutputStream(), Problems.of(status, code, detail));
    }
}
