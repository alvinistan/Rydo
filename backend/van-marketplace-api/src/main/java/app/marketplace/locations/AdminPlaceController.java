package app.marketplace.locations;

import app.marketplace.locations.PlaceDto.AdminPlaceView;
import app.marketplace.locations.PlaceDto.AdminPlaces;
import app.marketplace.locations.PlaceDto.PlaceInput;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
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

/** Only for the role ADMIN, see SecurityConfig. */
@RestController
@RequestMapping("/api/v1/admin/places")
@Tag(name = "Places, admin")
class AdminPlaceController {

    private final PlaceEditor editor;

    AdminPlaceController(PlaceEditor editor) {
        this.editor = editor;
    }

    @GetMapping
    @Operation(operationId = "listAdminPlaces", summary = "All places, also what is switched off, and the areas they belong to")
    AdminPlaces list() {
        return editor.everything();
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(operationId = "createPlace", summary = "Add a place")
    AdminPlaceView create(@Valid @RequestBody PlaceInput input) {
        return editor.save(null, input);
    }

    @PutMapping("/{id}")
    @Operation(operationId = "updatePlace", summary = "Change a place, confirm its position or switch it off")
    AdminPlaceView update(@PathVariable UUID id, @Valid @RequestBody PlaceInput input) {
        return editor.save(id, input);
    }
}
