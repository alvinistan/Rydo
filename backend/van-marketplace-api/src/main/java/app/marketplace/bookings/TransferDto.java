package app.marketplace.bookings;

import app.marketplace.locations.Places;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotNull;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

final class TransferDto {

    private TransferDto() {}

    @Schema(name = "MoveAnswer", description = "NONE: the time to answer is over and nothing was said")
    enum Answer { WAITING, ACCEPTED, OTHER_TRIP, REFUSED, NONE }

    @Schema(name = "MoveProblem", description = "Why passengers cannot be moved now")
    enum Problem { OFF, NOT_ON_SALE, NO_PASSENGERS, TOO_LATE, NO_TRIP }

    @Schema(name = "MoveSilence", description = "What happens without an answer")
    enum Silence { ACCEPT, REFUND }

    /** What a passenger sees about a move of the own booking. */
    @Schema(name = "BookingMove")
    record Move(
            @NotNull String fromCompany, @NotNull Instant fromDepartsAt, @NotNull List<String> fromSeats, @NotNull Instant movedAt, @NotNull Answer answer,
            @NotNull Instant answerBy, @NotNull Boolean mayRefuse, @NotNull Boolean mayChooseOther,
            @Schema(description = "What a refusal pays back") @NotNull BigDecimal refund, @NotNull Silence withoutAnswer) {}

    @Schema(name = "OtherTrip")
    record OtherTrip(
            @NotNull UUID tripId, @NotNull String company, @NotNull String vehicle, @NotNull Instant departsAt, @NotNull Instant arrivesAt,
            @NotNull Integer freeSeats) {}

    @Schema(name = "OtherTripInput")
    record OtherTripInput(@NotNull UUID tripId) {}

    @Schema(name = "MoveMoney", description = "Who gets what for the moved seats. Only admins see it")
    record Money(
            @NotNull BigDecimal customersPaid, @NotNull BigDecimal commission, @NotNull BigDecimal receives, @NotNull BigDecimal difference,
            @Schema(description = "Part of the difference for the platform. Empty while an admin has to decide") BigDecimal differenceToPlatform) {}

    @Schema(name = "MoveTarget")
    record Target(
            @NotNull UUID tripId, @NotNull String company, @NotNull String vehicle, @NotNull Instant departsAt, @NotNull Instant arrivesAt,
            @NotNull Integer seats, @NotNull Integer freeSeats, @Schema(description = "False when the free seats do not suffice") @NotNull Boolean possible,
            @Schema(description = "The seats that each booking of the plan would get, in the same order") @NotNull List<String> newSeats,
            @Schema(description = "What the first company keeps after the move") @NotNull BigDecimal firstCompanyGets, Money money) {}

    @Schema(name = "BookingToMove")
    record ToMove(
            @Schema(description = "For the company only after the passenger details are released") String reference, @Schema(description = "For the company only after the passenger details are released") String passenger, @NotNull Integer people, @NotNull String seats) {}

    @Schema(name = "MovedBooking")
    record Moved(
            @Schema(description = "For the company only after the passenger details are released") String reference, @Schema(description = "Only for admins") String passenger, @NotNull Integer people, @NotNull String fromSeats,
            @Schema(description = "Where the booking is now, also after the passenger chose another trip") @NotNull String company, @NotNull Instant departsAt,
            @Schema(description = "Empty after a refusal") @NotNull String seats, @NotNull Instant movedAt, @NotNull Answer answer, @NotNull Instant answerBy,
            @Schema(description = "For the trip it is on now. Empty after a refusal") Money money) {}

    @Schema(name = "MoveTerms")
    record Terms(
            @NotNull Boolean mayRefuse, @NotNull Boolean mayChooseOther, @NotNull BigDecimal refundPercent, @NotNull BigDecimal answerUntilHours,
            @NotNull Silence withoutAnswer) {}

    @Schema(name = "MovePlan")
    record Plan(
            @NotNull UUID tripId, @NotNull String company, @NotNull String vehicle, @NotNull Places.Name from, @NotNull Places.Name to,
            @NotNull Instant departsAt, @NotNull Integer seats, @Schema(description = "Seats sold") @NotNull Integer passengers, @NotNull List<ToMove> bookings,
            Problem problem,
            @Schema(description = "The last moment for a move, counted from the earliest trip") @NotNull Instant until,
            @Schema(description = "What the company gets when the trip runs") @NotNull BigDecimal earnsIfRuns, @NotNull Terms terms,
            @NotNull List<Target> targets, @NotNull List<Moved> moved) {}

    @Schema(name = "MoveInput")
    record MoveInput(@NotNull UUID toTripId) {}
}
