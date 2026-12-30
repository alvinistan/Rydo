package app.marketplace.carsharing;

import app.marketplace.carsharing.CarPriceOfferDto.Acceptance;
import app.marketplace.carsharing.CarPriceOfferDto.Counter;
import app.marketplace.carsharing.CarPriceOfferDto.NewOffer;
import app.marketplace.carsharing.CarPriceOfferDto.View;
import app.marketplace.carsharing.domain.Negotiation.Side;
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
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/** Passengers and owners each see only their own side of an offer. */
@RestController
@RequestMapping("/api/v1/car-sharing")
@Tag(name = "Car Sharing, price offers")
class CarPriceOfferController {

    private final CarPriceOffers offers;

    CarPriceOfferController(CarPriceOffers offers) {
        this.offers = offers;
    }

    @PostMapping("/trips/{id}/offers")
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(operationId = "offerCarSeatPrice", summary = "Offer the owner a lower price. It holds no seats")
    View offer(@PathVariable UUID id, @Valid @RequestBody NewOffer input) {
        return offers.offer(id, input);
    }

    @GetMapping("/offers")
    @Operation(operationId = "listMyCarPriceOffers", summary = "Offers that I made as a passenger, the open ones first")
    List<View> listMy() {
        return offers.list(Side.PASSENGER);
    }

    @GetMapping("/offers/{id}")
    @Operation(operationId = "getMyCarPriceOffer", summary = "One of these offers with every step")
    View getMy(@PathVariable UUID id) {
        return offers.get(id, Side.PASSENGER);
    }

    @PostMapping("/offers/{id}/counter")
    @Operation(operationId = "counterMyCarPriceOffer", summary = "Answer with another price")
    View counterMy(@PathVariable UUID id, @Valid @RequestBody Counter input) {
        return offers.counter(id, Side.PASSENGER, input);
    }

    @PostMapping("/offers/{id}/accept")
    @Operation(operationId = "acceptMyCarPriceOffer", summary = "Agree to the last price. The seats are booked only when the passenger pays")
    View acceptMy(@PathVariable UUID id, @Valid @RequestBody Acceptance input) {
        return offers.accept(id, Side.PASSENGER, input);
    }

    @PostMapping("/offers/{id}/refuse")
    @Operation(operationId = "refuseMyCarPriceOffer", summary = "End the talks")
    View refuseMy(@PathVariable UUID id) {
        return offers.refuse(id, Side.PASSENGER);
    }

    @PostMapping("/offers/{id}/withdraw")
    @Operation(operationId = "withdrawMyCarPriceOffer", summary = "Take my offer back, also after the owner has agreed, until I book")
    View withdraw(@PathVariable UUID id) {
        return offers.withdraw(id);
    }

    @GetMapping("/owner/offers")
    @Operation(operationId = "listReceivedCarPriceOffers", summary = "Offers for my trips, the open ones first")
    List<View> listReceived() {
        return offers.list(Side.OWNER);
    }

    @GetMapping("/owner/offers/{id}")
    @Operation(operationId = "getReceivedCarPriceOffer", summary = "One of these offers with every step")
    View getReceived(@PathVariable UUID id) {
        return offers.get(id, Side.OWNER);
    }

    @PostMapping("/owner/offers/{id}/counter")
    @Operation(operationId = "counterReceivedCarPriceOffer", summary = "Answer with another price")
    View counterReceived(@PathVariable UUID id, @Valid @RequestBody Counter input) {
        return offers.counter(id, Side.OWNER, input);
    }

    @PostMapping("/owner/offers/{id}/accept")
    @Operation(operationId = "acceptReceivedCarPriceOffer", summary = "Agree to the last price. The seats are booked only when the passenger pays")
    View acceptReceived(@PathVariable UUID id, @Valid @RequestBody Acceptance input) {
        return offers.accept(id, Side.OWNER, input);
    }

    @PostMapping("/owner/offers/{id}/refuse")
    @Operation(operationId = "refuseReceivedCarPriceOffer", summary = "End the talks")
    View refuseReceived(@PathVariable UUID id) {
        return offers.refuse(id, Side.OWNER);
    }
}
