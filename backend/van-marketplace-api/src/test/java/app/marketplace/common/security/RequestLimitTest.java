package app.marketplace.common.security;

import static org.assertj.core.api.Assertions.assertThat;

import java.util.UUID;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.mock.web.MockFilterChain;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.mock.web.MockHttpServletResponse;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.authority.AuthorityUtils;
import org.springframework.security.core.context.SecurityContextHolder;

class RequestLimitTest {

    private final RequestLimit limit = new RequestLimit(3, 5, response -> response.setStatus(429));

    @AfterEach
    void logOut() {
        SecurityContextHolder.clearContext();
    }

    @Test
    void peopleBehindOneAddressDoNotUseUpEachOthersRequests() throws Exception {
        assertThat(passed(50, "10.0.0.1")).isBetween(5, 10);
        logIn();
        assertThat(passed(50, "10.0.0.1")).isBetween(3, 6);
        logIn();
        assertThat(passed(2, "10.0.0.1")).isEqualTo(2);
        logOut();
        assertThat(passed(2, "10.0.0.2")).isEqualTo(2);
    }

    private void logIn() {
        SecurityContextHolder.getContext().setAuthentication(new UsernamePasswordAuthenticationToken(UUID.randomUUID().toString(), null, AuthorityUtils.createAuthorityList("ROLE_PASSENGER")));
    }

    /** A new minute may begin in between, so the tests above allow twice the limit. */
    private int passed(int requests, String address) throws Exception {
        int passed = 0;
        for (int i = 0; i < requests; i++) {
            var request = new MockHttpServletRequest("GET", "/api/v1/places");
            request.setRemoteAddr(address);
            var response = new MockHttpServletResponse();
            limit.doFilter(request, response, new MockFilterChain());
            passed += response.getStatus() == 200 ? 1 : 0;
        }
        return passed;
    }
}
