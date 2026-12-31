# Report: live tracking of vans

31 December 2026. This is the first part of phase 11 of the 14 phases. The rules are L1 to L6 in [Seat Reservation and Full Van Hire](../SRS/seat-reservation-and-full-van-hire.md#live-tracking).

## Built

- **Driver app:** before the trip starts it explains why it asks for the location. During the trip it sends the place every 10 seconds, also while the phone is locked, and Android shows a notification all that time. Without a connection the points wait in the phone. It stops when the trip ends, also when the company ends it. Each stop has a button for directions in the maps app
- **Passenger website and Android app:** the van on a map of the island, how old its place is, the expected arrival and how late it is. The page changes by itself
- **Sharing with family:** a link that needs no account and ends with the trip
- **Server:** a live connection that other features can use too, and a job that deletes points after 30 days

New tables: `driver_locations`, `trip_shares` (migration V29). New API: `/driver/trips/{id}/location`, `/bookings/{id}/tracking`, `/bookings/{id}/share`, `/tracking/shared`, and the WebSocket `/live`. `TripStop` now has its position.

## Differences from the design

- `driver_locations` is one table and not one for each month. At the size of the pilot deleting old points by their age is enough. Speed and direction are not stored, because nothing uses them
- The approved driver screen names the next stop on the map. Built instead: every stop in the list has its own directions button

## Not built yet

- The location was not tried on a real phone. The tests use a stand-in for it. Some phones stop apps in the background to save power, so this needs a test drive
- The map shows straight lines between the stops. Exact roads and an arrival time by traffic need a map provider
- Google asks for a declaration about the location service before the driver app goes to the Play Store
- Tamil and Sinhala texts need a check by a native speaker

## Tests

| Check | Result |
|---|---|
| Backend on PostgreSQL and Redis | 334 passed, 8 of them for this work |
| Browser tests with the real backend and database | 36 passed. The new one opens the page of a passenger and the page of family at the same time and moves the van |
| Website code | 85 passed |
| Database design rules | 149 passed for vans, 98 for Car Sharing |
| Android code | 54 passed, 3 of them new, analysis clean. The driver app builds |
