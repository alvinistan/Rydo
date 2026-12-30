# Report for phase 10: Full Van Hire

30 December 2026. In the 14 phases of the development analysis report this is most of phase 5.

## Built

- **Full vans at a fixed price:** passengers search a route and a day, see whole vans with their price, and hire one
- **Asking for a price:** place, day, time, passengers, large bags, vehicle size, air conditioning and a note. Up to 24 hours for companies to answer, and 12 more hours to decide
- **Companies** see only requests that one of their vans could drive. They answer with a van, a driver, a price, what is included, waiting hours and the price of an extra hour, and see the commission and what they get. They can take a price back or say that they are not interested
- **Accepting** holds the van for 8 minutes while the passenger pays, and makes one trip and one QR ticket for the group
- **One van, two ways of selling:** a company may offer a van whose seat trip has no customers. That trip pauses while the passenger pays, goes back on sale if the passenger does not, and is withdrawn when the hire is confirmed. One booked or held seat blocks the hire
- On the passenger website, the company website and in the passenger Android app, in three languages
- **Fixed on the way:** the seat page of a trip that was hired as a full van showed seats for LKR 0. It now says that the trip cannot be booked

## Tables and API

- V15: `private_hire_requests`, `fare_quotes`, `private_hire_dismissals`, and `passenger_count` in `bookings`. V14 is kept for Car Sharing
- `/bookings/full-van`, and 10 operations under `/private-hires` for requests, prices and leads

## Tests

| Check | Result |
|---|---|
| Backend on PostgreSQL and Redis | 213 passed, 10 of them for Full Van Hire |
| Browser tests with the real backend and database | 27 passed, 2 of them for Full Van Hire |
| Database design rules | 133 passed for vans, 97 for Car Sharing |
| Android code | 29 passed, analysis clean. These use a stand-in for the server |

The Full Van Hire part of the Android app has not been tried against the real server or on a real phone.

## Differences from the plan and the approved screens

- Prices are for the whole trip. The price for each kilometre and the minimum fare of the first brief are not in the approved screens and are not built.
- Requests are one way. The arrival time is estimated from the route.
- The company form also asks for the driver, because a van can have several.

## Not done yet

- Extra charges during the trip, with the approval of the passenger
- Cancelling a paid hire: with refunds
- Messages to companies about new requests, and to passengers about new prices: with notifications. Until then both have to open the page
- **A payment gateway** and **an SMS company** are still pending. Payment is only a marked test
- Tamil and Sinhala texts are drafts by Claude and need a native speaker

## Next

Extra charges with approval, then moving passengers to another van.
