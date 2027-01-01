# Report: full testing

31 December 2026. This is phase 13 of the 14 phases (16 of the main plan): load, security and restore tests. Tests on real phones are still missing.

## Load

`load/run.ts` uses the server like the apps do: search, open a trip, book a seat, pay with the test payment, look at the own trips. Java, PostgreSQL and Redis shared **two processors**, Java had at most 1 GB, and the test ran on two other processors of the same machine.

| Target of the brief | Tested with | Result |
|---|---|---|
| 100 active users | 100 passengers for 60 seconds, one step every 1 to 2 seconds | 1,314 seats sold and paid, no error |
| 50 attempts at once on one trip | 50 people for one seat, then 50 people for 9 seats | One got it, then 9 got one. The others were told that the seat is taken |
| 500 vehicles, 1,000 trips a day | 500 vans, 30,100 trips on 30 days, 270,900 seats | Searches stay fast |
| 100 GPS sessions | 100 vans that send their place every 10 seconds, and 100 people at the live map, at the same time as the passengers | No connection lost |

No seat was sold twice.

| Step | Half of the calls within | 95 of 100 within |
|---|---|---|
| Search | 14 ms | 150 ms |
| Open a trip | 7 ms | 25 ms |
| Book a seat | 17 ms | 79 ms |
| Pay | 15 ms | 79 ms |
| Send the place of a van | 6 ms | 49 ms |
| 50 bookings at the same moment on one trip | 97 ms | 151 ms |

In the first seconds after a start the server is much slower: 100 people who booked at the same moment then waited 1.7 seconds, and the slowest 3.5. There is no network in these times, so on a phone they are longer.

**Found and fixed:** the first run read whole tables for the driver of a trip and for each search. Eight indexes (migration V39) and a better search query made the search in the database about ten times faster and took the drivers' query off the list of slow queries.

**Size of the server:** two processors and 4 GB are enough for these targets. Real passengers will show whether that stays so. More servers can share the work, because the rules about seats are in the database.

## Backup and restore (R17)

`infrastructure/scripts/backup.sh` saves the database and the encrypted papers. `restore.sh` puts them into an empty database and an empty folder, checks the backup for damage first, and refuses a database that is in use. `test-restore.sh` does both and compares every row, rule, index and trigger.

- 490,978 rows: saved in 2 seconds, restored in 9 seconds, all the same. The server started on the copy and answered a search, and the copy still refused to delete a money record
- A damaged backup was refused
- GitHub's checks now repeat this with the database that the browser tests filled

Automatic daily backups come with AWS. **DATA_KEY must be kept apart from the backups.** Without it the papers, bank account numbers and authenticator secrets in a backup cannot be read.

## Security

| Checked | Result |
|---|---|
| Every address of the server without login | Only the 20 on a fixed list answer, and the vehicle catalogue. A new one makes the test fail until somebody decides (`AccessTest`) |
| Every admin address as passenger, company, driver and support | All refused |
| Trip, booking, payment, van, driver, papers and help request of another company | Another approved company and a passenger tried every address: nothing seen, nothing changed. The other kinds of records have their own tests |
| Too many requests | **Was missing outside login.** Now 300 a minute for a person who is logged in and 3,000 for an address, counted by each server |
| Libraries | 148 of the server, 236 of the websites and 139 of the apps: none with a known security problem. GitHub's checks now repeat this |
| Database queries | Values are always passed apart from the query |
| Login | Codes, passwords and sessions are stored only as hashes, attempts are limited, and a stolen session token is noticed |
| Uploads | The content decides what a file is, the place is taken out of photos, papers are encrypted |

Known and not solved:

- Somebody who knows the email address of an admin can block the login of that admin for 15 minutes by trying wrong passwords. On AWS the admin website should also be behind a list of allowed people
- Somebody with many addresses can make the server send many login codes, which cost money. The server stops at `LOGIN_CODES_PER_DAY` (3,000), but then nobody else gets a code either, so Cloudflare must limit such requests before the start
- The rules for the browser (Content-Security-Policy and others) come with the web server on AWS
- This was a review by Claude. A test by an outside security company before the public start is still advisable

## The 17 required situations

| No. | Situation | Test |
|---|---|---|
| 1 | Not more passengers than registered seats | `CompanyRegistrationTest.aVehicleIsApprovedOnlyWithTheSeatsOfItsRegistration`, `BookingsTest.wrongBookingsAreRefusedWithAReason` |
| 2 | No driver on two trips | `TripsTest.theVanAndTheDriverAreReservedUntilHalfAnHourAfterArrival`, `daysOffAndTripsExcludeEachOther` |
| 3 | No van on two trips | `TripsTest.twentyTripsForOneVanAtOnceGiveOneTrip` |
| 4 | No trip for a driver who is not verified | `TripsTest.onlyAnApprovedCompanyWithAnApprovedVanAndDriverSells` |
| 5 | No assignment for a suspended driver | `CompanyRegistrationTest.aSuspendedDriverGetsNoVehicle`, `FinishingTripsTest.anEmptyTripAndASuspendedDriverDoNotStart` |
| 6 | One seat, one passenger | `BookingsTest.fiftyPeopleWantTheSameSeat`, load test |
| 7 | Seats or the whole van, never both | `FullVanHireTest.seatsAndTheWholeVanAreNeverSoldTogether`, `aSeatAndAHireAtTheSameMoment` |
| 8 | A repeated payment message counts once | `BookingsTest.aRepeatedMessageOfTheProviderCountsOnce` |
| 9 | An expired booking takes no seat | `BookingsTest.seatsThatAreNotPaidInTimeAreFreeAgain`, `lateMoneyConfirmsOnlyWhileTheSeatIsFree` |
| 10 | Cash due is not cash collected | `CashTest.whatIsDueIsNotCollected` |
| 11 | No owner reaches the van of another | `CompanyRegistrationTest.nobodyReachesAVehicleOfAnotherCompany`, `AccessTest` |
| 12 | Replacing a driver is recorded | `TripsTest.replacingADriverIsRecordedAndBothAreTold` |
| 13 | The passenger approves extra charges | `FullVanHireTest.anExtraChargeIsPaidOnlyAfterTheApproval` |
| 14 | A ticket boards once | `BoardingTest.aTicketBoardsOnce` |
| 15 | No tracking after the trip | `TrackingTest.theLocationIsSharedOnlyDuringTheTrip` |
| 16 | No way around the check of a van | `TripsTest.onlyAnApprovedCompanyWithAnApprovedVanAndDriverSells`, `papersMustLastUntilTheTripEnds` |
| 17 | A backup can be restored | `infrastructure/scripts/test-restore.sh` |

All of them run through the real API on a real PostgreSQL. The booking journeys also run in a browser.

## Tests

| Check | Result |
|---|---|
| Backend on PostgreSQL and Redis | 405 passed |
| Browser tests with the real backend and database | 46 passed on GitHub |
| Database design rules | 154 passed for vans, 124 for Car Sharing |

The code of the websites and apps has not changed since the last pull request.

## Accessibility of the websites

Every page that the browser tests visit is now checked against the rules of WCAG 2.2 AA that a program can check, and for sideways scrolling on a small phone. The first run found tables that could not be moved with the keyboard, and names of seats and payout links that differed from the text on the screen. All are fixed, and a new problem makes the test fail.

## Accessibility of the Android apps

`packages/mobile-core/test/accessible.dart` checks the screen where an app test ends, and every screen that the tests open in Tamil, Sinhala and English on a small phone. It uses the rules that come with Flutter: contrast, at least 48 by 48 for anything to tap, and a name for screen readers.

One problem was found and fixed: blue labels such as "On the road" had a contrast of 4.20 instead of 4.5. Their text now has the darker blue that the websites use for links.

Two things are left out of the size rule: a button that is partly scrolled out of sight, because only the part in sight is measured, and a phone number that can only be selected to copy it. The ticket scanner is checked as on a phone that does not allow the camera.

## Not done yet

- Tests on real Android phones, which need a server on the internet
- A real payment gateway and SMS company
- A check of accessibility by people who use a screen reader, and of the Tamil and Sinhala texts by native speakers
