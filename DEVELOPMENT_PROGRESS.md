# Development progress

Updated after each finished phase. A feature counts as completed only when its screens, its API and its database tables work together and are tested. The 14 phases are those of the [development analysis report](https://claude.ai/artifact/DTcD1hBautMsQopTidvHBb), which the project owner approved on 30 December 2026. The numbers in brackets are the phases of the main plan.

**Last update:** 30 December 2026, after the security fixes and the logo.

| Phase | Status | Works today | Still missing |
|---|---|---|---|
| 1 Repository audit | Completed | The report | |
| 2 Architecture and database (0 to 2) | Partly | Backend, three websites, two Android apps, vehicle catalogue | Tables are added together with their features |
| 3 Login and users (3) | Partly | SMS code login, staff login with an authenticator app, sessions, passenger and admin accounts | Company, driver and car owner accounts, a page to add staff, **an SMS company** |
| 4 Seat Reservation (7, 8, 9, 11) | Not started | | Everything. The rules are tested in the database design only |
| 5 Full Van Hire (10) | Not started | | Everything |
| 6 Companies, owners and drivers (4, 5, 6) | In progress | | Registration, documents, bank account, vans, drivers, assignment |
| 7 Car Sharing registration | Not started | | Needs phase 6 |
| 8 Car Sharing trips and prices | Partly | Approvals, opening, price rules | Trips, seats, offers, bookings |
| 9 Payments and finance (12) | Partly | Settings for commission, refunds, cash and payouts | All calculations and records, **a payment gateway** |
| 10 Admin panel | Partly | Vehicle catalogue, business rules | A page comes with each feature |
| 11 Maps, tracking, safety (7, 13, 14) | Not started | | Everything, **a map provider** |
| 12 Screens and languages (15) | Partly | Login, account and admin pages in three languages, the logo | Most of the 190 approved screens, a language check by native speakers |
| 13 Testing (16) | Partly | Tests for everything built | Load, security and restore tests, real phones |
| 14 Production deployment (17, 18) | Checks only | Automatic checks on GitHub | AWS, domain, monitoring, backups |

## Car Sharing

The Car Sharing work keeps this section up to date.

| Part | State |
|---|---|
| Approvals, opening and settings | Done, [PR 9](https://github.com/alvinistan/rydo/pull/9) |
| Everything else: registration, cars, trips, offers, bookings, payment | Not started |

## Pending: needs a provider

| Service | State | What happens until then |
|---|---|---|
| SMS | **Pending.** No company is connected | Login codes cannot be sent. On development machines they go to a file; a real server refuses that setting |
| Payment gateway | **Pending.** None is chosen, and there is no payment code | Nobody can pay |
| Maps | **Pending.** None is chosen | No maps |

## Milestones

| Date | Milestone | Commits and pull request | Tables | Tests |
|---|---|---|---|---|
| 28 Dec 2026 | Foundation | [PR 1](https://github.com/alvinistan/rydo/pull/1), merged as 69d5e2c | V1: 4 | Checks on GitHub passed |
| 30 Dec 2026 | Booking design, vehicle catalogue, login, business rules | [PR 2](https://github.com/alvinistan/rydo/pull/2), up to 8aa2bac | V2 to V4: 12 | Backend 88, web 33, browser 15, Android code 14 |
| 30 Dec 2026 | Car Sharing approvals, opening and settings | [PR 9](https://github.com/alvinistan/rydo/pull/9), merged as 7af4606 | V5 and V6 | Checks on GitHub passed |
| 30 Dec 2026 | Security fixes from the report, logo and app icon | [PR 8](https://github.com/alvinistan/rydo/pull/8) | None | Backend 93, web 33, browser 15, Android code 14 |
