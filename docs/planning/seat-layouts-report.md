# Report: seat layouts and seats for sale

1 January 2027. The rules are S1 to S7 in [Seat Reservation and Full Van Hire](../SRS/seat-reservation-and-full-van-hire.md#seat-layouts-and-seats-for-sale).

## Built

- **Registering a van**, on the company website and in the driver app: the company chooses Standard (10 seats), Bus-style (7 on sale, the last row unavailable), No seats or its own layout, and sees the van from above
- **Selling a trip**, on both: the seats of this trip can be made unavailable before publishing and later. Booked seats stay
- **Booking**, on the passenger website and in the passenger app: unavailable seats are grey with a red cross and cannot be chosen, booked seats look different, and the numbers count only seats on sale
- **Trip page of the company:** registration number, passenger seats, available, unavailable, booked and remaining seats, with the picture
- **Admin website:** "Van trips and seats" for one day, the seats of a trip, who changed them and when, a link to its money, and the layouts of a van with their earlier versions

Migration V49 adds `trips.closed_seats`, `trips.own_seats` and the table `trip_seat_changes`, and a guard on `trip_seats`. Existing trips keep their seats and bookings.

| API | For |
|---|---|
| `GET /vehicles/seat-templates?seats=` | The ready layouts for a number of seats |
| `POST /vehicles`, `PUT /vehicles/{id}` with `seatTemplate` | The layout of a van |
| `POST /trips`, `PUT /trips/{id}` with `closedSeats` | The seats of a trip while it is written |
| `GET` and `PUT /trips/{id}/seats` | The seats of a trip at any time before it starts |
| `GET /admin/trips?day=`, `GET /admin/trips/{id}/seats` | The admin pages |

## Know before using it

- The full price of a hired van does not change with the number of available seats
- Admins can look at the seats of a trip but not change them
- Tamil and Sinhala texts need a check by a native speaker

## Tests

| Check | Result |
|---|---|
| Backend on PostgreSQL and Redis | 441 passed, 11 of them for the seats |
| Browser tests with the real backend and database | 52, one of them from registering a van to the admin pages |
| Website code | 95 passed |
| Database design rules | 170 passed for vans, 132 for Car Sharing |
| Android code | 83 passed, analysis clean. Not tried on a real phone |
