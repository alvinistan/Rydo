# Report: notifications

31 December 2026. This is the second part of phase 11 of the 14 phases. The rules are M1 to M6 in [Seat Reservation and Full Van Hire](../SRS/seat-reservation-and-full-van-hire.md#notifications).

## Built

- **Passenger website and Android app:** a bell with the number of new notifications, and a page with all of them. A notification opens its booking, request or shared car
- **Company website:** the same for the company, with an entry in the menu
- **Driver app:** trips given or taken away, checks of papers, and the messages of the company for an owner who drives
- **New messages:** prices for a hire request, answers to an extra charge, a started trip, a new driver, refunds sent, payouts, results of every check, and papers that end soon
- **Reminders:** to the passenger on the day before the trip

New table: `notifications`. New column: `bookings.reminded_at` (migration V30). New API: `/notifications`, `/notifications/unread`, `/notifications/read`.

## Differences from the design

- The texts are files in the backend, not a table that an admin edits. No approved screen edits them
- There are no switches to turn notifications off, because the page with them is not agreed yet

## Not built yet

- **Push**, so that a locked phone rings: needs a Firebase account
- **SMS:** the texts are written, but no company is connected
- **Email:** no service is connected
- "Your van is near" and a hint about trips with few bookings
- Tamil and Sinhala texts need a check by a native speaker

## Tests

| Check | Result |
|---|---|
| Backend on PostgreSQL and Redis | 349 passed |
| Browser tests with the real backend and database | 37 passed |
| Website code | 87 passed |
| Database design rules | 149 passed for vans, 102 for Car Sharing |
| Android code | 57 passed, analysis clean. Not tried on a real phone |
