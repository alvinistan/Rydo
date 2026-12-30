package app.marketplace.common.security;

import app.marketplace.common.config.MarketplaceProperties;
import app.marketplace.common.error.Problems;
import app.marketplace.common.web.RequestIdFilter;
import jakarta.servlet.http.HttpServletResponse;
import java.io.IOException;
import java.time.Duration;
import java.util.List;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.HttpMethod;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.web.SecurityFilterChain;
import org.springframework.web.cors.CorsConfiguration;
import org.springframework.web.cors.CorsConfigurationSource;
import org.springframework.web.cors.UrlBasedCorsConfigurationSource;
import tools.jackson.databind.json.JsonMapper;

/**
 * Closed by default: a new endpoint answers nobody until it is opened here. Callers prove who they are with a
 * signed token. Login, which hands out the tokens, arrives in Phase 3.
 */
@Configuration
class SecurityConfig {

    private static final String[] PUBLIC_GET = {
        "/api/v1/config",
        "/api/v1/openapi.json",
        "/api/v1/docs/**",
        "/api/v1/vehicle-catalogue/**",
        "/api/v1/car-sharing/status",
        "/actuator/health",
        "/actuator/health/liveness",
        "/actuator/health/readiness",
    };

    @Bean
    SecurityFilterChain api(HttpSecurity http, JsonMapper json) throws Exception {
        return http.authorizeHttpRequests(requests -> requests
                        .requestMatchers(HttpMethod.GET, PUBLIC_GET).permitAll()
                        .requestMatchers("/api/v1/admin/**").hasRole("ADMIN")
                        .anyRequest().denyAll())
                .oauth2ResourceServer(tokens -> tokens
                        .jwt(jwt -> jwt.jwtAuthenticationConverter(AccessTokens.roles()))
                        .authenticationEntryPoint((request, response, e) -> write(
                                json, response, HttpStatus.UNAUTHORIZED, "UNAUTHENTICATED", "Please log in.")))
                // Tokens travel in a header and no cookies are accepted, so there is nothing for CSRF to abuse.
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
        cors.setAllowedHeaders(List.of("Authorization", "Content-Type", "Idempotency-Key", RequestIdFilter.HEADER));
        cors.setExposedHeaders(List.of(RequestIdFilter.HEADER));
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
