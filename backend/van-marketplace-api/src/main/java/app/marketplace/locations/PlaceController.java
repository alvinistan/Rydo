package app.marketplace.locations;

import app.marketplace.locations.PlaceDto.PlaceView;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Size;
import java.time.Duration;
import java.util.List;
import org.springframework.http.CacheControl;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/places")
@Tag(name = "Places")
class PlaceController {

    private final PlaceSearch search;

    PlaceController(PlaceSearch search) {
        this.search = search;
    }

    @GetMapping
    @Operation(operationId = "searchPlaces", summary = "Up to 10 places by name, in English, Tamil or Sinhala. Without words: the main places")
    ResponseEntity<List<PlaceView>> search(@RequestParam(required = false) @Size(max = 60) String q) {
        return ResponseEntity.ok().cacheControl(CacheControl.maxAge(Duration.ofMinutes(5)).cachePublic()).body(search.byName(q));
    }

    /** A position is personal, so the answer is not kept by shared caches. */
    @GetMapping("/nearby")
    @Operation(operationId = "nearbyPlaces", summary = "Up to 10 places within 30 km, nearest first")
    ResponseEntity<List<PlaceView>> nearby(
            @RequestParam @DecimalMin("5.8") @DecimalMax("10.0") double latitude,
            @RequestParam @DecimalMin("79.4") @DecimalMax("82.0") double longitude) {
        return ResponseEntity.ok().cacheControl(CacheControl.noStore()).body(search.near(latitude, longitude));
    }
}
