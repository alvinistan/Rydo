package app.marketplace.trips;

import app.marketplace.inventory.Seats;
import java.util.UUID;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

/** Tells a company the day before that less than a third of the seats are sold, while there is time to do something. The inbox drops what was told before. */
@Component
@Transactional
class FewBookingsCheck {

    private final JdbcClient jdbc;
    private final TripSales trips;
    private final Seats seats;
    private final ApplicationEventPublisher events;

    FewBookingsCheck(JdbcClient jdbc, TripSales trips, Seats seats, ApplicationEventPublisher events) {
        this.jdbc = jdbc;
        this.trips = trips;
        this.seats = seats;
        this.events = events;
    }

    @Scheduled(fixedDelay = 3_600_000, initialDelay = 330_000)
    public void tell() {
        var ids = jdbc.sql("""
                SELECT id FROM trips WHERE status = 'PUBLISHED' AND product_type <> 'PRIVATE_HIRE'
                  AND departs_at BETWEEN now() + interval '8 hours' AND now() + interval '24 hours' ORDER BY departs_at LIMIT 1000
                """).query(UUID.class).list();
        var few = seats.counts(ids).values().stream().filter(one -> one.total() > 0 && one.booked() * 3 < one.total()).toList();
        var found = trips.summaries(few.stream().map(Seats.Counts::tripId).toList());
        few.forEach(one -> events.publishEvent(new FewBookings(found.get(one.tripId()), one.booked(), one.total())));
    }
}
