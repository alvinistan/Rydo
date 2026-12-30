# Report for phases 7 to 9 and 11: Seat Reservation

30 December 2026. In the 14 phases of the development analysis report this is most of phase 4.

## Built

- **Places and routes:** towns, stops, distances and travel times, managed by the admin
- **Return trips:** a company plans a trip with a van, a driver, stops, prices and a way of selling, then puts it on sale, changes it or cancels it
- **Daily services:** repeated on chosen weekdays. The server creates the trips, each with its own seats
- **One trip at a time:** the database refuses overlapping trips for a van or a driver
- **Passengers, on the website and in the Android app:** search, filters, trip details, seat map with ladies seats, pickup and drop-off, names, payment in test mode, a QR ticket for each seat, and "My trips"
- **Seats:** held for 8 minutes while paying, which the admin can change. Two people cannot get the same seat
- **The transfer notice** has to be accepted before paying, and the accepted text is stored with the booking
- **Home** has the three approved options. Full Van Hire and Car Sharing say that they open soon

## Tables and API

- V12 and V13: `scheduled_services`, `scheduled_service_stops`, `trips`, `trip_mode_overrides`, `trip_stops`, `trip_assignments`, `driver_assignment_history`, `trip_seats`, `occupancies`, `status_history`, `bookings`, `seat_holds`, `booking_passengers`, `booking_seats`, `payments`, `payment_events`, `tickets`
- 28 operations: `/trips` 12, `/scheduled-services` 7, `/bookings` 5, `/payments` 4
- The Android app adds no table and no API

## Tests

| Check | Result |
|---|---|
| Backend on PostgreSQL and Redis | 203 passed |
| Web components and texts | 73 passed |
| Browser tests with the real backend and database | 25 passed. On this machine 20 passed in one run, and the other 5 after they were updated for the new home page. GitHub's check of pull request 14 passed |
| Database design rules | 133 passed for vans, 97 for Car Sharing |
| Android code | 26 passed, analysis clean |
| The passenger app against the real server, run once by hand in a browser | Passed: search, two seats, login, test payment, two tickets |

The Android app has not been tried on a real phone.

## Differences from the plan and the approved screens

- The page for a daily service also asks for stops, the arrival time and has a pause, which were not drawn.
- The website pages after choosing a seat were not drawn. They follow the app screens.
- Left out of the app until their part exists: "Leaving soon near you" and the current location (maps), the Alerts tab and "Tell me when one appears" (notifications), the choice of a payment method (payment gateway), and tickets without internet.
- A change to a daily service does not change days that are already booked, because passengers cannot be told yet.

## Not done yet

- Scanning tickets in the driver app
- Cancelling a paid booking: with refunds
- Moving passengers to another van: after Full Van Hire
- The company's page of all bookings
- **A payment gateway** is not chosen, so payment is only a marked test. A production server refuses to start with it. **An SMS company** is not connected
- Tamil and Sinhala texts are drafts by Claude and need a native speaker

## Next

Full Van Hire, then moving passengers.
