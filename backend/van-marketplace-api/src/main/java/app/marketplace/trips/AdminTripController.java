package app.marketplace.trips;

import app.marketplace.trips.TripDto.AdminTrip;
import app.marketplace.trips.TripDto.AdminTripSeats;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/** Only for the role ADMIN, see SecurityConfig. Admins look at seats but do not change them, so that no booking loses its seat. */
@RestController
@RequestMapping("/api/v1/admin/trips")
@Tag(name = "Trips, admin")
class AdminTripController {

    private final TripSeatPlans plans;

    AdminTripController(TripSeatPlans plans) {
        this.plans = plans;
    }

    @GetMapping
    @Operation(operationId = "listAdminTrips", summary = "Trips of all companies that leave on one day, with their seats")
    List<AdminTrip> list(@RequestParam LocalDate day) {
        return plans.on(day);
    }

    @GetMapping("/{id}/seats")
    @Operation(operationId = "getAdminTripSeats", summary = "The seats of a trip and every change of what is for sale")
    AdminTripSeats seats(@PathVariable UUID id) {
        return plans.detail(id);
    }
}
