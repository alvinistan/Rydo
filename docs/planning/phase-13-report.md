# Report: ticket scanning

31 December 2026. This finishes the boarding part of Seat Reservation (phase 4 of the 14 phases) and the driver app. The rules are K1 to K7 in [Seat Reservation and Full Van Hire](../SRS/seat-reservation-and-full-van-hire.md#boarding).

## Built

- **Driver app:** the passenger list becomes the boarding list when the trip starts. It counts who is on board. The driver scans the QR code, types the ticket number, or taps the passenger. A good ticket is green over the whole screen, a used or wrong one is red with the reason
- **A passenger did not come:** the driver chooses the booking. The passenger gets a message. For a cash booking nobody then pays or owes anything, and the payout of the trip no longer waits for that cash
- **Company website:** who is on board and who did not come. The company can record a missing cash passenger, also after the trip
- **Every check is kept,** also the refused ones

New table: `ticket_scans` (migration V27). New API: `/driver/trips/{id}/boarding`, `/driver/trips/{id}/missed`, `/trips/{id}/boarding`, `/trips/{id}/missed`.

The driver app now asks for the camera. Without it, typing the number still works.

## Not built yet

- Scanning needs the internet. Without a connection the driver sees an error and cannot board anybody in the app
- The camera was not tried on a real phone. The tests use a stand-in for it
- Text messages are not sent on a real server until an SMS company is connected
- Scanning tickets of shared cars
- Tamil and Sinhala texts need a check by a native speaker

## Tests

| Check | Result |
|---|---|
| Backend on PostgreSQL and Redis | 326 passed, 7 of them for this work. One lets 10 scans of the same ticket arrive at once: one boards |
| Browser tests with the real backend and database | 35 passed. The one for cash now also has a passenger who does not come |
| Website code | 84 passed |
| Database design rules | 147 passed for vans, 98 for Car Sharing |
| Android code | 51 passed, 1 of them new, analysis clean |
