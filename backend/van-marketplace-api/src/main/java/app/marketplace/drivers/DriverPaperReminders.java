package app.marketplace.drivers;

import app.marketplace.common.files.PaperEnding;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

/** Tells the company a month and a week before a paper ends. The inbox drops what was told before. */
@Component
@Transactional
class DriverPaperReminders {

    private final DriverProfiles profiles;
    private final Drivers drivers;
    private final ApplicationEventPublisher events;

    DriverPaperReminders(DriverProfiles profiles, Drivers drivers, ApplicationEventPublisher events) {
        this.profiles = profiles;
        this.drivers = drivers;
        this.events = events;
    }

    @Scheduled(fixedDelay = 21_600_000, initialDelay = 270_000)
    public void run() {
        for (var paper : profiles.documents().ending()) {
            drivers.find(paper.parentId()).filter(driver -> driver.state() != DriverState.INACTIVE).ifPresent(driver -> events.publishEvent(new PaperEnding(
                    PaperEnding.Of.DRIVER, driver.ownerId(), driver.id(), driver.fullName(), paper.on(), paper.once(drivers.today()))));
        }
    }
}
