package app.marketplace.common.security;

import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import java.io.IOException;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.atomic.AtomicInteger;
import org.springframework.web.filter.OncePerRequestFilter;

/**
 * Stops a caller who sends far more requests than any app does. Whoever is logged in counts alone, because thousands of mobile users can
 * share one address. Each server counts for itself; login has its own, stricter limits in the database.
 */
class RequestLimit extends OncePerRequestFilter {

    private record Minute(long number, Map<String, AtomicInteger> requests) {}

    interface Refusal {
        void write(HttpServletResponse response) throws IOException;
    }

    private final int person;
    private final int address;
    private final Refusal refusal;
    private volatile Minute minute = new Minute(0, new ConcurrentHashMap<>());

    RequestLimit(int person, int address, Refusal refusal) {
        this.person = person;
        this.address = address;
        this.refusal = refusal;
    }

    @Override
    protected boolean shouldNotFilter(HttpServletRequest request) {
        return request.getRequestURI().startsWith("/actuator/");
    }

    @Override
    protected void doFilterInternal(HttpServletRequest request, HttpServletResponse response, FilterChain chain) throws ServletException, IOException {
        var user = CurrentUser.ifLoggedIn();
        var caller = user.map(Object::toString).orElseGet(request::getRemoteAddr);
        if (count(caller, System.currentTimeMillis() / 60_000) > (user.isPresent() ? person : address)) {
            response.setHeader("Retry-After", "60");
            refusal.write(response);
            return;
        }
        chain.doFilter(request, response);
    }

    private int count(String caller, long now) {
        var current = minute;
        if (current.number() != now) {
            synchronized (this) {
                if (minute.number() != now) {
                    minute = new Minute(now, new ConcurrentHashMap<>());
                }
                current = minute;
            }
        }
        return current.requests().computeIfAbsent(caller, key -> new AtomicInteger()).incrementAndGet();
    }
}
