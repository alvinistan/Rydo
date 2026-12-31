# Development progress

Updated after each finished phase. A feature counts as completed only when its screens, its API and its database tables work together and are tested. The 14 phases are those of the [development analysis report](https://claude.ai/artifact/DTcD1hBautMsQopTidvHBb), which the project owner approved on 30 December 2026. The numbers in brackets are the phases of the main plan.

**Last update:** 31 December 2026, after the day of a shared car trip.

| Phase | Status | Works today | Still missing |
|---|---|---|---|
| 1 Repository audit | Completed | The report | |
| 2 Architecture and database (0 to 2) | Partly | Backend, three websites, two Android apps, vehicle catalogue | Tables are added together with their features |
| 3 Login and users (3) | Partly | SMS code login, staff login with an authenticator app, sessions, passenger, company, driver, car owner and admin accounts | A page to add staff, **an SMS company** |
| 4 Seat Reservation (7, 8, 9, 11) | Partly | Companies sell return trips and daily services. Passengers search, choose seats, pay in test mode, and get a QR ticket, on the website and in the Android app. A van, a driver or a seat cannot be booked twice. A company or an admin moves the passengers of a trip with few bookings to another van, and each passenger accepts, takes another trip or refuses. A passenger can cancel a paid booking, and a company can cancel a trip with passengers. The refund follows by itself. **Moving is switched off on a real server** until text messages and real refunds work. The driver scans the tickets at the door, each boards once, and records who did not come | The company's page of all bookings, a test on a real phone |
| 5 Full Van Hire (10) | Partly | Passengers hire a whole van at a fixed price, or ask companies for a price and accept one, pay in test mode and get a QR ticket, on the website and in the Android app. Companies answer requests on their website. An unsold seat trip of the same van gives way. The company can ask for an extra charge, which is paid only after the passenger approves it | Asking for an extra charge in the driver app, messages about new requests and prices, a test on a real phone |
| 6 Companies, owners and drivers (4, 5, 6) | Partly | Company registration, papers, bank account check, several vans with photos, papers and seats, main and backup drivers, days off, the checks by an admin, the schedule of each van and driver, earnings and payout statements | Business rules for one company |
| 7 Car Sharing registration | Partly | On the website and in the Android app: registration of the person, licence, bank account and several cars. The checks and approval by an admin | A test on a real phone |
| 8 Car Sharing trips and prices | Partly | Approvals, opening, price rules. On the website and in the Android app: owners publish one-way, return and weekly trips with their own seat price, and visitors search and open them. Passengers book seats, pay in test mode and get one QR ticket; the owner sees who comes. Passengers offer a lower price, the owner accepts, refuses or answers with another price, and the agreed price is booked and paid. Paid seats can be cancelled with a refund, and the owner sees the earnings. The owner checks tickets with the camera or by name, starts and finishes the trip and says who did not come | Payouts, live position, reviews, a test on a real phone |
| 9 Payments and finance (12) | Partly | Settings for commission, refunds, cash and payouts. A payment record for each booking and a test payment that is refused on a production server. Commission, company earnings and price differences are written down for every booking and always add up. Refunds with their steps for the passenger and the admin, in test mode. A trip is started and finished by its driver or by the company, and then the price difference is given out under the policy or by an admin. A passenger can pay the driver in cash where an admin allows it: the driver or the company records what was taken, the passenger gets a receipt, and the commission comes from the next payout. An admin records the money that arrives from the payment company. On the payout day each company gets a statement, its trips are paid only when they are finished and the money has arrived, and an admin gives the list of transfers to the bank and records its answer. Companies see their earnings on their website, and owners who drive also in the driver app | Extra charges in the payouts, correcting a wrong cash record, passengers with cash who do not come, a bank list in the layout of the real bank, **a payment gateway** |
| 10 Admin panel | Partly | Dashboard of waiting checks, companies, drivers, vans, bank accounts, vehicle catalogue, places and routes, business rules, Car Sharing approvals, car owners and registered cars | A page comes with each feature |
| 11 Maps, tracking, safety (7, 13, 14) | Not started | | Everything, **a map provider** |
| 12 Screens and languages (15) | Partly | Login, account, company registration, vans, drivers, admin checks, the driver's papers, trips and passenger list in three languages, the logo | Most of the 190 approved screens, a language check by native speakers |
| 13 Testing (16) | Partly | Tests for everything built | Load, security and restore tests, real phones |
| 14 Production deployment (17, 18) | Checks only | Automatic checks on GitHub | AWS, domain, monitoring, backups |

## Car Sharing

The Car Sharing work keeps this section up to date.

| Part | State |
|---|---|
| Approvals, opening and settings | Done, [PR 9](https://github.com/alvinistan/rydo/pull/9) |
| Car owner registration, cars and their approval | Done on the website. A car owner uses the same login, person, licence, bank account and vehicle records as the van services, and is asked for no address and no extra insurance. Such an owner cannot offer vans until an address is added and checked |
| Registration in the Android app | Done. Tried against the real server, not yet on a real phone |
| Trips and search | Done on the website and in the Android app, which was tried against the real server but not yet on a real phone. An owner plans trips while Car Sharing is closed, but can publish only while it is open. A car or a driver cannot be on a van trip and a shared trip at the same time. Visitors see neither the number plate nor the phone of the owner |
| Booking seats | Done on the website and in the Android app, with a test payment. Seats are held while the passenger pays and are free again when the time is over. After payment the passenger gets one ticket for all seats and sees the number plate and the phone of the owner, and the owner sees names and phones. A trip with paid seats keeps its time, price and seats for them. Money that comes too late goes back by itself |
| Cancelling a paid booking, commission and earnings | Done on the website and in the Android app, in test mode. A passenger gets back what the terms of the booking say, and everything when the owner cancels. Commission, service fee and earnings are written down for every booking and always add up. The owner sees the earnings of each trip. Paying them out is not built yet |
| Price offers | Done on the website and in the Android app, which was tried against the real server but not yet on a real phone. Either side answers in turn within the time and the limits that the admin sets. Every step is kept and cannot be changed. Seats are booked only when both agree and the passenger has paid; after that the price is fixed. The SMS for each step waits for an SMS provider |
| The day of the trip | Done on the website and in the Android app. The owner checks tickets by name or with the camera, starts and finishes the trip and says who did not come. The camera was not tried on a real phone |
| Payouts to car owners | Done with test payments on the website, the admin website and in the Android app. Not yet tried on a real phone. The bank list has a general layout until a bank is chosen |
| Tracking, reviews | Not started |

## Pending: needs a provider

| Service | State | What happens until then |
|---|---|---|
| SMS | **Pending.** No company is connected | Login codes cannot be sent. On development machines they go to a file; a real server refuses that setting |
| Payment gateway | **Pending.** None is chosen | Only a test payment, marked as a test on the page. A production server refuses to start with it, so nobody can pay for real |
| Maps | **Pending.** None is chosen | No maps. Distances are estimates until an admin enters the real ones |

## Milestones

| Date | Milestone | Commits and pull request | Tables | Tests |
|---|---|---|---|---|
| 28 Dec 2026 | Foundation | [PR 1](https://github.com/alvinistan/rydo/pull/1), merged as 69d5e2c | V1: 4 | Checks on GitHub passed |
| 30 Dec 2026 | Booking design, vehicle catalogue, login, business rules | [PR 2](https://github.com/alvinistan/rydo/pull/2), up to 8aa2bac | V2 to V4: 12 | Backend 88, web 33, browser 15, Android code 14 |
| 30 Dec 2026 | Car Sharing approvals, opening and settings | [PR 9](https://github.com/alvinistan/rydo/pull/9), merged as 7af4606 | V5 and V6 | Checks on GitHub passed |
| 30 Dec 2026 | Security fixes from the report, logo and app icon | [PR 8](https://github.com/alvinistan/rydo/pull/8), merged as 7fc1586 | None | Backend 93, web 33, browser 15, Android code 14 |
| 30 Dec 2026 | Company, van and driver registration with the checks by an admin | [PR 10](https://github.com/alvinistan/rydo/pull/10), merged as 6c1891b | V7 to V9: 16 | Backend 143, web 47, browser 20, Android code 17. [Report](docs/planning/phase-4-6-report.md) |
| 30 Dec 2026 | Places and routes | [PR 11](https://github.com/alvinistan/rydo/pull/11), merged as b2354fd | V10: 2 | Backend 158, web 54, browser 21 |
| 30 Dec 2026 | Car owner registration with the checks by an admin | [PR 12](https://github.com/alvinistan/rydo/pull/12), merged as 37e57e1 | V11: 5 new, 1 new column in `owners` | Backend 162, web 51, browser 22, Android code 17, database rules 97 for Car Sharing |
| 30 Dec 2026 | Car owner registration in the Android app | [PR 13](https://github.com/alvinistan/rydo/pull/13), merged as 064b462 | None | Android code 19 |
| 30 Dec 2026 | Seat Reservation on the server and the websites | [PR 14](https://github.com/alvinistan/rydo/pull/14), merged as 87dddd0 | V12 and V13: 17 | Backend 203, web 73, browser 25, database rules 133 for vans and 97 for Car Sharing |
| 30 Dec 2026 | Seat Reservation in the passenger Android app | [PR 15](https://github.com/alvinistan/rydo/pull/15), merged as fb3e633 | None | Android code 26. [Report](docs/planning/phase-7-11-report.md) |
| 30 Dec 2026 | Car Sharing trips and search on the website, a leak of database connections closed | [PR 17](https://github.com/alvinistan/rydo/pull/17), merged as 4596204 | V14: 4 | Backend 216, web 80, browser 26, Android code 26, database rules 98 for Car Sharing |
| 30 Dec 2026 | Full Van Hire with extra charges | [PR 16](https://github.com/alvinistan/rydo/pull/16), merged as 7114e51 | V15 and V16: 4 new, 1 new column each in `bookings` and `payments` | Backend 228, browser 28, Android code 30, database rules 135 for vans and 98 for Car Sharing. [Report](docs/planning/phase-10-report.md) |
| 31 Dec 2026 | Car Sharing trips and search in the Android app | [PR 18](https://github.com/alvinistan/rydo/pull/18), merged as 6731cd8 | None | Android code 37, web 80 |
| 31 Dec 2026 | Moving passengers to another van | [PR 19](https://github.com/alvinistan/rydo/pull/19), merged as 07f54e1 | V18: 3 new | Backend 244, web 80, browser 29, Android code 38, database rules 135 for vans and 98 for Car Sharing. [Report](docs/planning/phase-11-transfers-report.md) |
| 31 Dec 2026 | Cancelling, refunds and money records | [PR 20](https://github.com/alvinistan/rydo/pull/20), merged as 0540496 | V20: 3 new | Backend 256, web 80, browser 30, Android code 39, database rules 137 for vans and 98 for Car Sharing |
| 31 Dec 2026 | Booking seats in shared cars | [PR 21](https://github.com/alvinistan/rydo/pull/21), merged as e3ac986 | V21: 3 new, 1 new column each in `cs_trip_seats`, `payments` and `ledger_entries` | Backend 267, web 80, browser 31, Android code 41, database rules 98 for Car Sharing |
| 31 Dec 2026 | Starting and finishing trips in the driver app and on the company website, price differences for the admin | [PR 22](https://github.com/alvinistan/rydo/pull/22), merged as be4babf | V22: 1 new | Backend 277, web 82, browser 31, Android code 43, database rules 137 for vans and 98 for Car Sharing |
| 31 Dec 2026 | Price offers for seats in shared cars | [PR 24](https://github.com/alvinistan/rydo/pull/24), merged as 98a432a | V23: 2 new, 1 new column in `cs_bookings` | Backend 289, web 82, browser 32, Android code 45, database rules 98 for Car Sharing |
| 31 Dec 2026 | Payouts to companies: money received, statements, lists for the bank, earnings pages | [PR 23](https://github.com/alvinistan/rydo/pull/23), merged as 27e8aa8 | V24: 5 new, 2 new columns in `payments`, 1 in `commissions` | Backend 302, web 84, browser 33, Android code 46, database rules 137 for vans and 98 for Car Sharing |
| 31 Dec 2026 | Cash to the driver, recorded in the driver app or by the company | [PR 26](https://github.com/alvinistan/rydo/pull/26), merged as 0e35c99 | V25: 2 new, 1 new view | Backend 312, web 84, browser 34, Android code 48, database rules 141 for vans and 98 for Car Sharing |
| 31 Dec 2026 | Cancelling paid seats in shared cars, refunds and owner earnings | [PR 25](https://github.com/alvinistan/rydo/pull/25), merged as 777b681 | V26: 1 new, 1 new account in `ledger_entries` | Backend 319, web 84, browser 35, Android code 50, database rules 98 for Car Sharing |
| 31 Dec 2026 | Ticket scanning in the driver app, passengers who did not come | [PR 27](https://github.com/alvinistan/rydo/pull/27), merged as 734a5d0 | V27: 1 new | Backend 326, web 84, browser 35, Android code 51, database rules 147 for vans and 98 for Car Sharing. [Report](docs/planning/phase-13-report.md) |
| 31 Dec 2026 | Starting and finishing shared car trips, checking tickets, passengers who did not come | [PR 28](https://github.com/alvinistan/rydo/pull/28), merged as 6768cc3 | V28: no new table, new rules on `cs_trips`, `cs_tickets` and `cs_bookings` | Backend 333, web 85, browser 36, Android code 52, database rules 102 for Car Sharing |
| 31 Dec 2026 | Payouts to car owners: statements, lists for the bank, pages for owners and the admin | [PR 30](https://github.com/alvinistan/rydo/pull/30) | V31: no new table, 1 new column each in `cs_money_lines` and `payout_files` | Backend 340, web 85, browser 37, Android code 52, database rules 111 for Car Sharing |
