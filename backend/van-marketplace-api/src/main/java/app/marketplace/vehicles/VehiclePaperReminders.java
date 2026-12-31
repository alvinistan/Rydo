package app.marketplace.vehicles;

import app.marketplace.common.files.Documents;
import app.marketplace.common.files.PaperEnding;
import java.time.LocalDate;
import java.util.stream.Collectors;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

/** Tells the company a month and a week before a paper ends. The inbox drops what was told before. */
@Component
@Transactional
class VehiclePaperReminders {

    private final Vehicles vehicles;
    private final TripVehicles trips;
    private final ApplicationEventPublisher events;

    VehiclePaperReminders(Vehicles vehicles, TripVehicles trips, ApplicationEventPublisher events) {
        this.vehicles = vehicles;
        this.trips = trips;
        this.events = events;
    }

    @Scheduled(fixedDelay = 21_600_000, initialDelay = 270_000)
    public void run() {
        var today = LocalDate.now(vehicles.zone());
        var ending = vehicles.documents().ending();
        var found = trips.byId(ending.stream().map(Documents.Ending::parentId).collect(Collectors.toSet()));
        for (var paper : ending) {
            var vehicle = found.get(paper.parentId());
            if (vehicle != null && vehicle.onSale()) {
                events.publishEvent(new PaperEnding(
                        PaperEnding.Of.VEHICLE, vehicle.ownerId(), vehicle.id(), vehicle.registrationNumber(), paper.on(), paper.once(today)));
            }
        }
    }
}
