# Report: moving passengers to another van

31 December 2026. In the 14 phases of the development analysis report this belongs to phase 4, Seat Reservation. The rules are T1 to T8 and F1 to F6 in the [requirements](../SRS/seat-reservation-and-full-van-hire.md).

## Built

- **Company website:** a trip shows its passengers and what the company gets for each. From there the company sees the other vans on the same route and day, the seats that everybody would get, and what it earns with and without a move
- **Admin website:** a list of trips with few bookings that have another van to go to, and the same page with the division of the money
- **The move:** all passengers of the trip move together and at once, until 3 hours before the earlier departure (an admin setting). They keep their booking number and price, and get a new seat, a new ticket and a text message. The old ticket stops working. The empty trip is closed, and its van and driver are free again
- **Passengers**, on the website and in the Android app: see what changes, then accept, choose another trip at the price already paid, or refuse and get the money back. The terms are those that counted when they were moved
- **Money:** commission once. The receiving company gets its own seat price, at most what is left after commission. The difference follows the policy of the admin
- Two moves, a booking and a move, or a move and a hire of the same van at the same moment cannot overbook a van

## Switched off on a real server

`TRANSFERS_ENABLED` is off unless it is set. Passengers must be told that their van changed, and who refuses must get the money. Both need companies that are not connected yet: SMS and payments. Until then the pages say that moving is not switched on.

## Tables and API

- V18: `trip_transfers`, `booking_transfers`, `transfer_responses`. Their rows cannot be changed or deleted
- `/trips/{id}/transfers`, `/admin/transfers`, `/admin/trips/{id}/transfers`, and `/bookings/{id}/move/` with `trips`, `accept`, `other-trip` and `refuse`

## Tests

| Check | Result |
|---|---|
| Backend on PostgreSQL and Redis | 244 passed, 16 of them for moving passengers |
| Browser tests with the real backend and database | 29 passed, 1 of them for a move with three passengers and all three answers |
| Website code | 80 passed |
| Database design rules | 135 passed for vans, 98 for Car Sharing |
| Android code | 38 passed together with Car Sharing, analysis clean. These use a stand-in for the server |

The Android screens have not been tried against the real server or on a real phone.

## Differences from the approved screens

- The money of a move is shown, but not yet booked: ledger, payouts and the full money record come with the finance phase
- After a move the company does not yet see a summary of its earnings before and after, for the same reason
- The progress of a refund (sent, received) comes with refunds. Until then the page says that we tell the passenger when the money is sent

## Not confirmed by Kani

The starting values for a refusal: 100% back, an answer until 1 hour before departure, and no answer means travelling. An admin can change them.

## Next

Payments, refunds and payouts.
