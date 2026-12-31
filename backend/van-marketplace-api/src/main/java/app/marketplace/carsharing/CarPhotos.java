package app.marketplace.carsharing;

import app.marketplace.carsharing.CarTripRepository.Trip;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.files.Pictures;
import app.marketplace.common.security.CurrentUser;
import app.marketplace.drivers.Drivers;
import app.marketplace.vehicles.TripVehicles;
import app.marketplace.vehicles.VehicleDto.PhotoView;
import io.swagger.v3.oas.annotations.media.Schema;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Photos of the registration that passengers see. Those with the number plate are only for people who have paid. */
@Service
@Transactional(readOnly = true)
class CarPhotos {

    @Schema(name = "CarPhotoView")
    enum View { LEFT, RIGHT, INSIDE_FRONT, INSIDE_SEATS }

    @Schema(name = "CarBookingPhoto")
    enum OfBooking { CAR, OWNER }

    private final JdbcClient jdbc;
    private final CarTripSearch search;
    private final CarTripRepository trips;
    private final TripVehicles vehicles;
    private final Drivers drivers;
    private final Pictures pictures;

    CarPhotos(JdbcClient jdbc, CarTripSearch search, CarTripRepository trips, TripVehicles vehicles, Drivers drivers, Pictures pictures) {
        this.jdbc = jdbc;
        this.search = search;
        this.trips = trips;
        this.vehicles = vehicles;
        this.drivers = drivers;
        this.pictures = pictures;
    }

    ResponseEntity<byte[]> car(UUID tripId, View view) {
        return pictures.show(vehicles.photo(onSale(tripId).vehicleId(), PhotoView.valueOf(view.name())));
    }

    /** Only for people who are logged in, so that nobody can collect faces. */
    ResponseEntity<byte[]> owner(UUID tripId) {
        return pictures.show(drivers.photo(onSale(tripId).driverId()));
    }

    /** Helps to find the car and its owner in the street. As with the phone number, this ends with the trip. */
    ResponseEntity<byte[]> ofBooking(UUID bookingId, OfBooking what) {
        var trip = jdbc.sql("SELECT trip_id FROM cs_bookings WHERE id = ? AND passenger_id = ? AND status = 'CONFIRMED'")
                .params(bookingId, CurrentUser.id()).query(UUID.class).optional().flatMap(trips::find).filter(CarBookings::underWay)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "BOOKING_NOT_FOUND", "There is no such booking."));
        return pictures.show(what == OfBooking.CAR ? vehicles.photo(trip.vehicleId(), PhotoView.FRONT) : drivers.photo(trip.driverId()));
    }

    private Trip onSale(UUID tripId) {
        search.detail(tripId);
        return trips.find(tripId).orElseThrow();
    }
}
