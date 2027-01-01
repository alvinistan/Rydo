package app.marketplace.carsharing;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

final class CarMessageDto {

    private CarMessageDto() {}

    @Schema(name = "CarMessage")
    record Message(@NotNull Long id, @NotNull @Schema(description = "Written by whoever is asking") Boolean mine, @NotNull String text, @NotNull Instant at) {}

    @Schema(name = "CarMessages", description = "What the passenger and the owner of one booking wrote to each other")
    record Talk(
            @NotNull UUID bookingId, @Schema(description = "Missing for the owner before the passenger details are released") String booking, @NotNull UUID tripId, @Schema(description = "The name of the other person. Missing for the owner before the passenger details are released") String name,
            @Schema(description = "Of the other person. Empty when the trip is over") String phone,
            @NotNull @Schema(description = "False when nobody can write any more") Boolean open, @NotNull List<Message> messages) {}

    @Schema(name = "CarMessageInput")
    record Input(@NotBlank @Size(max = 500) String text) {}
}
