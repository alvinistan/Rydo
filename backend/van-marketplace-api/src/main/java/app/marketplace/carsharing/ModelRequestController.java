package app.marketplace.carsharing;

import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/** Owners ask for a model, admins answer. The admin paths need the role ADMIN, see SecurityConfig. */
@RestController
class ModelRequestController {

    private static final String MINE = "/api/v1/car-sharing/model-requests";
    private static final String ADMIN = "/api/v1/admin/car-sharing/model-requests";

    private final ModelRequests requests;

    ModelRequestController(ModelRequests requests) {
        this.requests = requests;
    }

    @GetMapping(MINE)
    @Tag(name = "Car Sharing, owner")
    @Operation(operationId = "listMyModelRequests", summary = "Car models that I asked for, the newest first")
    List<ModelRequests.View> mine() {
        return requests.mine();
    }

    @PostMapping(MINE)
    @ResponseStatus(HttpStatus.CREATED)
    @Tag(name = "Car Sharing, owner")
    @Operation(operationId = "requestCarModel", summary = "Ask for a car model that is not in the list")
    List<ModelRequests.View> add(@Valid @RequestBody ModelRequests.Input input) {
        return requests.add(input.model());
    }

    @GetMapping(ADMIN)
    @Tag(name = "Car Sharing, admin")
    @Operation(operationId = "listModelRequests", summary = "Car models that owners miss, the oldest first")
    List<ModelRequests.View> open() {
        return requests.open();
    }

    @PostMapping(ADMIN + "/{id}/decision")
    @Tag(name = "Car Sharing, admin")
    @Operation(operationId = "decideModelRequest", summary = "Say that a model was added to the catalogue, or refuse it")
    List<ModelRequests.View> decide(@PathVariable UUID id, @Valid @RequestBody ModelRequests.Decision input) {
        return requests.decide(id, input.added());
    }
}
