package app.marketplace.locations;

import app.marketplace.locations.PlaceDto.StopInput;
import app.marketplace.locations.PlaceDto.StopView;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/owner/stops")
@Tag(name = "Places")
class CompanyStopController {

    private final CompanyStops stops;

    CompanyStopController(CompanyStops stops) {
        this.stops = stops;
    }

    @GetMapping
    @Operation(operationId = "listCompanyStops", summary = "Own pickup and drop-off points of the company")
    List<StopView> list() {
        return stops.list();
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(operationId = "createCompanyStop", summary = "Add a pickup or drop-off point")
    StopView create(@Valid @RequestBody StopInput input) {
        return stops.create(input);
    }

    @PutMapping("/{id}")
    @Operation(operationId = "updateCompanyStop", summary = "Change a stop or switch it off")
    StopView update(@PathVariable UUID id, @Valid @RequestBody StopInput input) {
        return stops.update(id, input);
    }
}
