package app.marketplace.tracking;

import app.marketplace.common.live.LiveSource;
import app.marketplace.tracking.TrackingDto.Now;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.function.Function;
import java.util.stream.Collectors;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

/** The live connections of passengers, and of the people who have their link. */
@Configuration(proxyBeanMethods = false)
class LiveVans {

    static final String BOOKING = "booking";
    static final String SHARE = "share";

    private record Source(String kind, Function<Set<UUID>, Map<UUID, Now>> read) implements LiveSource {
        @Override
        public Map<UUID, Now> now(Set<UUID> ids) {
            return read.apply(ids);
        }
    }

    @Bean
    LiveSource liveBookings(Tracking tracking) {
        return new Source(BOOKING, tracking::now);
    }

    @Bean
    LiveSource liveShares(Tracking tracking) {
        return new Source(SHARE, ids -> {
            var bookings = tracking.bookingsOf(ids);
            var now = tracking.now(bookings.values());
            return bookings.entrySet().stream().filter(entry -> now.containsKey(entry.getValue()))
                    .collect(Collectors.toMap(Map.Entry::getKey, entry -> now.get(entry.getValue())));
        });
    }
}
