package app.marketplace.routes;

import app.marketplace.routes.RouteDto.RouteInput;
import app.marketplace.routes.RouteDto.RouteView;
import app.marketplace.routes.RouteDto.TravelView;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1")
@Tag(name = "Routes")
class RouteController {

    private final Routes routes;

    RouteController(Routes routes) {
        this.routes = routes;
    }

    @GetMapping("/routes/travel")
    @Operation(operationId = "getRoadTravel", summary = "Distance and travel time between two places")
    TravelView travel(@RequestParam UUID from, @RequestParam UUID to) {
        return routes.travel(from, to);
    }

    @GetMapping("/admin/routes")
    @Operation(operationId = "listAdminRoutes", summary = "Routes in use, with distance and travel time")
    List<RouteView> list() {
        return routes.list();
    }

    @PutMapping("/admin/routes")
    @Operation(operationId = "saveRoute", summary = "Set the real distance and travel time between two places")
    RouteView save(@Valid @RequestBody RouteInput input) {
        return routes.save(input);
    }
}
