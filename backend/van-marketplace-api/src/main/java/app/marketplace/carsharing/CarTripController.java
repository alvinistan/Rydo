package app.marketplace.carsharing;

import app.marketplace.carsharing.CarTripDto.CancelInput;
import app.marketplace.carsharing.CarTripDto.Choices;
import app.marketplace.carsharing.CarTripDto.Day;
import app.marketplace.carsharing.CarTripDto.EndInput;
import app.marketplace.carsharing.CarTripDto.LadiesInput;
import app.marketplace.carsharing.CarTripDto.NewTrip;
import app.marketplace.carsharing.CarTripDto.Offer;
import app.marketplace.carsharing.CarTripDto.OfferDetail;
import app.marketplace.carsharing.CarTripDto.PlanInput;
import app.marketplace.carsharing.CarTripDto.PlanView;
import app.marketplace.carsharing.CarTripDto.SeatView;
import app.marketplace.carsharing.CarTripDto.SeatsInput;
import app.marketplace.carsharing.CarTripDto.TripInput;
import app.marketplace.carsharing.CarTripDto.View;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/** Passengers find trips without a login. Everything under "owner" is about the person who is logged in. */
@RestController
@RequestMapping("/api/v1/car-sharing")
@Tag(name = "Car Sharing, trips")
class CarTripController {

    private final CarTripSearch search;
    private final CarTrips trips;
    private final CarTripPlans plans;

    CarTripController(CarTripSearch search, CarTrips trips, CarTripPlans plans) {
        this.search = search;
        this.trips = trips;
        this.plans = plans;
    }

    @GetMapping("/trips")
    @Operation(operationId = "searchCarTrips", summary = "Shared cars that can be booked now, by time of pickup. Refused while Car Sharing is closed")
    List<Offer> search(
            @RequestParam UUID from, @RequestParam UUID to, @RequestParam(required = false) UUID via, @RequestParam LocalDate date,
            @RequestParam(defaultValue = "1") @Min(1) @Max(20) int passengers) {
        return search.search(from, to, via, date, passengers);
    }

    @GetMapping("/trip-days")
    @Operation(operationId = "listCarTripDays", summary = "The days with shared cars in the 30 days from this one, with the lowest price of each")
    List<Day> days(
            @RequestParam UUID from, @RequestParam UUID to, @RequestParam(required = false) UUID via, @RequestParam LocalDate date,
            @RequestParam(defaultValue = "1") @Min(1) @Max(20) int passengers) {
        return search.days(from, to, via, date, passengers);
    }

    @GetMapping("/trips/{id}")
    @Operation(operationId = "getCarOffer", summary = "One shared car for passengers, with its stops, seats and features")
    OfferDetail offer(@PathVariable UUID id) {
        return search.detail(id);
    }

    @GetMapping("/owner/trips")
    @Operation(operationId = "listMyCarTrips", summary = "My trips: the last 90 days and all that are planned")
    List<View> list() {
        return trips.list();
    }

    @GetMapping("/owner/trip-choices")
    @Operation(operationId = "getCarTripChoices", summary = "My cars with what stops each at this time, and the limits for a trip")
    Choices choices(@RequestParam Instant departsAt, @RequestParam Instant arrivesAt) {
        return trips.choices(departsAt, arrivesAt);
    }

    @PostMapping("/owner/trips")
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(operationId = "createCarTrip", summary = "Write a trip as a draft, and the way back as a second one")
    List<View> create(@Valid @RequestBody NewTrip input) {
        return trips.create(input);
    }

    @GetMapping("/owner/trips/{id}")
    @Operation(operationId = "getMyCarTrip", summary = "One of my trips")
    View get(@PathVariable UUID id) {
        return trips.get(id);
    }

    @PutMapping("/owner/trips/{id}")
    @Operation(operationId = "updateCarTrip", summary = "Change a draft")
    View update(@PathVariable UUID id, @Valid @RequestBody TripInput input) {
        return trips.update(id, input);
    }

    @PostMapping("/owner/trips/{id}/publish")
    @Operation(operationId = "publishCarTrip", summary = "Show a draft to passengers. Reserves the car and the driver")
    View publish(@PathVariable UUID id) {
        return trips.publish(id);
    }

    @PostMapping("/owner/trips/{id}/unpublish")
    @Operation(operationId = "unpublishCarTrip", summary = "Take a trip that nobody has asked for off sale, to change it")
    View unpublish(@PathVariable UUID id) {
        return trips.unpublish(id);
    }

    @PostMapping("/owner/trips/{id}/cancel")
    @Operation(operationId = "cancelCarTrip", summary = "Cancel a trip, or skip a day of a weekly trip. Passengers get everything back")
    View cancel(@PathVariable UUID id, @Valid @RequestBody(required = false) CancelInput input) {
        return trips.cancel(id, input != null && Boolean.TRUE.equals(input.refundPassengers()));
    }

    @PostMapping("/owner/trips/{id}/start")
    @Operation(operationId = "startCarTrip", summary = "Start the trip, from one hour before departure. Ends booking and cancelling")
    View start(@PathVariable UUID id) {
        return trips.start(id);
    }

    @PostMapping("/owner/trips/{id}/complete")
    @Operation(operationId = "completeCarTrip", summary = "Finish the trip and say who did not come")
    View complete(@PathVariable UUID id, @Valid @RequestBody EndInput input) {
        return trips.complete(id, input.absent());
    }

    @PutMapping("/owner/trips/{id}/seats")
    @Operation(operationId = "changeCarTripSeats", summary = "Offer more or fewer seats")
    View seats(@PathVariable UUID id, @Valid @RequestBody SeatsInput input) {
        return trips.seats(id, input.seats());
    }

    @GetMapping("/owner/trips/{id}/seats")
    @Operation(operationId = "listCarTripSeats", summary = "The seats of my trip")
    List<SeatView> seatList(@PathVariable UUID id) {
        return trips.seatList(id);
    }

    @PutMapping("/owner/trips/{id}/ladies-seats")
    @Operation(operationId = "keepCarSeatsForWomen", summary = "Keep these seats for women. Seats that somebody has booked stay as they are")
    List<SeatView> ladies(@PathVariable UUID id, @Valid @RequestBody LadiesInput input) {
        return trips.ladies(id, input.seatNos());
    }

    @GetMapping("/owner/plans")
    @Operation(operationId = "listCarTripPlans", summary = "My weekly trips with their next days")
    List<PlanView> plans() {
        return plans.list();
    }

    @PostMapping("/owner/plans")
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(operationId = "createCarTripPlan", summary = "Repeat a trip every week. Its next days go on sale at once")
    PlanView createPlan(@Valid @RequestBody PlanInput input) {
        return plans.create(input);
    }

    @GetMapping("/owner/plans/{id}")
    @Operation(operationId = "getCarTripPlan", summary = "One weekly trip")
    PlanView plan(@PathVariable UUID id) {
        return plans.get(id);
    }

    @PutMapping("/owner/plans/{id}")
    @Operation(operationId = "updateCarTripPlan", summary = "Change a weekly trip and its coming days that nobody has asked for")
    PlanView updatePlan(@PathVariable UUID id, @Valid @RequestBody PlanInput input) {
        return plans.update(id, input);
    }

    @PostMapping("/owner/plans/{id}/end")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Operation(operationId = "endCarTripPlan", summary = "End a weekly trip and take its coming days off sale")
    void endPlan(@PathVariable UUID id) {
        plans.end(id);
    }
}
