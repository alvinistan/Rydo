package app.marketplace.carsharing;

import app.marketplace.carsharing.CarMessageDto.Input;
import app.marketplace.carsharing.CarMessageDto.Talk;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/car-sharing/bookings/{id}/messages")
@Tag(name = "Car Sharing messages")
class CarMessageController {

    private final CarMessages messages;

    CarMessageController(CarMessages messages) {
        this.messages = messages;
    }

    @GetMapping
    @Operation(operationId = "getCarMessages", summary = "How to reach the other person of a paid booking. For both of them")
    Talk of(@PathVariable UUID id) {
        return messages.of(id);
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(operationId = "sendCarMessage", summary = "Write to the other person, until the trip is over")
    Talk send(@PathVariable UUID id, @Valid @RequestBody Input input) {
        return messages.send(id, input.text());
    }
}
