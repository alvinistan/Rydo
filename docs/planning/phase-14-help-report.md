# Report: help and emergencies

31 December 2026. This is the third part of phase 11 of the 14 phases. The rules are N1 to N6 in [Seat Reservation and Full Van Hire](../SRS/seat-reservation-and-full-van-hire.md#help-and-emergencies).

## Built

- **Passenger website and Android app:** an emergency button with the numbers of the police and the ambulance, which also alerts the team. Questions about a booking, a payment, a driver, a lost item or something else, with the answers of the team
- **Driver app:** "Get help" on every trip: emergency, breakdown, delay, closed road, "I can't drive this trip", and a passenger who did not come
- **Admin website:** an emergency stands on top of the dashboard. A page with everybody who waits, with the person, the trip and the company to call, answers, notes for the team, and the last place of the van in an emergency

New tables: `support_tickets`, `support_messages` (migration V32). New API: `/help`, `/help/emergency`, `/help/{id}`, `/help/{id}/messages`, `/admin/help`, `/admin/help/{id}` with `messages`, `close` and `van-place`.

## Know before using it for real

- **Somebody must watch.** An emergency appears in the admin website within about ten seconds, but only if a member of the team has it open. Nobody's phone rings yet. The page tells the person to call the police or an ambulance first
- The text message to the company about a driver's problem waits for an SMS company

## Not built yet

- Deciding a refund out of a complaint, and answers of the company in a dispute
- Emergency button inside a shared car trip: the general help page works for these passengers, but the trip is not attached
- Tamil and Sinhala texts need a check by a native speaker

## Tests

| Check | Result |
|---|---|
| Backend on PostgreSQL and Redis | 365 passed |
| Browser tests with the real backend and database | 40 passed |
| Website code | 89 passed |
| Database design rules | 149 passed for vans, 111 for Car Sharing |
| Android code | 63 passed, analysis clean. Not tried on a real phone |

## The audit log

The same pull request adds the approved page "Audit logs" to the admin website: who changed what, when and why, with search by person, booking or vehicle, dates and kind of action, and a download for a spreadsheet. A download is itself written to the log. New API: `/admin/audit-log`, `/admin/audit-log/file`. The decisions on companies, vans, drivers and bank accounts now keep their reason in the log.

- The details of an entry show the names and states as the server knows them, in English
- The checks of Car Sharing do not keep their reason in this log yet. It is on the page of the car owner or car
