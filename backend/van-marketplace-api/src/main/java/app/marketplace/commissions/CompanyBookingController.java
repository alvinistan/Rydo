package app.marketplace.commissions;

import app.marketplace.commissions.MoneyDto.CompanyBookingPage;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/owner/bookings")
@Tag(name = "Bookings of a company")
class CompanyBookingController {

    private final CompanyBookings bookings;

    CompanyBookingController(CompanyBookings bookings) {
        this.bookings = bookings;
    }

    @GetMapping
    @Operation(operationId = "listCompanyBookings", summary = "Every confirmed booking of the own company and its money, the newest first")
    CompanyBookingPage list(@RequestParam(required = false) Long before) {
        return bookings.list(before);
    }
}
