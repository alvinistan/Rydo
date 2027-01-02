# Car Sharing: architecture and plan

The third booking service, next to Seat Reservation and Full Van Hire. Private car owners offer the free seats of a journey they make anyway. Requirements: message of the project owner, 30 December 2026.

**Status:** Phases 1 to 4 work from database to screen, on the website and in the Android app: approvals, opening and settings, registration of car owners and their cars, publishing, repeating and finding trips, and booking seats with a test payment. The Android app was tried against the real server, not yet on a real phone. No real money can be paid yet, and a paid booking cannot be cancelled yet. Car Sharing stays closed until [both approvals](legal-and-providers.md) are recorded and an admin opens it.

**Decided by the project owner on 1 January 2027:** seats have a fixed price. The car owner sets it, and passengers book at that price or not at all. Price offers and negotiation, built as `V23`, were removed with `V47`.

**Decided by the project owner on 2 January 2027:** the price of a seat cannot change once the trip was published. Seats are chosen with a row of buttons: available is ash grey, booked apple green, pending yellow, ladies orange and not available red. Ladies seats are reserved for women and never tell who has booked them. Built with `V50`.

**Decided on 30 December 2026:** there is no cost sharing and no cost calculation. The normal vehicle insurance is enough to register a car. Passengers and owners see nothing about the approvals.

## 1. What exists and what is reused

| Part | Today | Car Sharing |
|---|---|---|
| Login, roles, users | Built | Reuses it. No second account |
| Owner, licence, bank account | Built | Reuses `owners`, `drivers` and `owner_bank_accounts`, so nobody is checked twice |
| Vehicles and documents | Built | Reuses both. The five car models are in the catalogue |
| Business rules in the admin dashboard | Built | Same table, own product type `CAR_SHARING` |
| Places, routes, map provider | Places and routes built. No map provider yet | Reuses them |
| Payments, refunds, ledger, payouts | Test payment built. The rest is designed, main phase 12 | Reuses them. Every row names its own service |
| Notifications, audit | Audit built, notifications in main phase 14 | Reuses them |
| Trips, seats, bookings, transfers of the van services | Seat Reservation built, the rest in main phases 10 and 11 | **Not used.** Car Sharing has its own |

The approved van screens stay as they are. The Car Sharing screens are separate pages of the same design.

## 2. Architecture

One new backend module, `carsharing`, with its own tables. All their names start with `cs_`.

```mermaid
flowchart LR
  subgraph Own[Car Sharing only]
    CS[carsharing<br/>approvals, trips, seats,<br/>bookings, tracking, reviews, safety]
  end
  subgraph Van[Van services, unchanged]
    T[trips, inventory, bookings,<br/>privatehire]
  end
  subgraph Shared
    P[users, owners, drivers, vehicles,<br/>catalogue, locations, routes]
    M[payments, refunds, settlements,<br/>businessrules, notifications]
    C[(One calendar:<br/>occupancies)]
  end
  CS --> P
  CS --> M
  T --> P
  T --> M
  CS -. database trigger .-> C
  T -. database trigger .-> C
```

The two services never call each other. They meet only in the calendar, so that a car or a driver is never on a van trip and a shared trip at the same time.

### States

| Record | States |
|---|---|
| Owner, car | PENDING, MORE_INFO, VERIFIED, REJECTED, SUSPENDED |
| Trip | DRAFT, PUBLISHED, IN_PROGRESS, COMPLETED, CANCELLED |
| Booking | PENDING_PAYMENT (seats held), CONFIRMED, COMPLETED, CANCELLED, EXPIRED, NO_SHOW |

## 3. Rules the database enforces

Tested with `verify_car_sharing.py`: 129 checks, including 50 simultaneous attempts on one seat.

| Group | Rule |
|---|---|
| Opening | No trip is published or booked while Car Sharing is closed. An admin can open it only while one legal and one insurance approval are valid. It closes by itself when one ends, and both must also be valid on the day of travel |
| Approval | An admin approves the owner and each car. The owner needs a verified identity, licence and bank account. A car needs its registration, normal vehicle insurance and revenue licence, valid until the trip ends. No extra passenger insurance is asked for |
| Calendar | No overlapping trips for a car or driver across all three services, and none during leave |
| Seat price | The owner sets it before the trip is published. After that it is fixed, also when the trip is taken off sale and published again. An admin can set a lowest and a highest price, but does not have to |
| Fixed price | A booking costs exactly the published price for each seat. The old price offers are a closed record: nothing can be added, changed or deleted |
| Seats | One seat, one booking. A group gets all its seats or none. A hold ends by itself when the payment time is over |
| Price | It never changes after booking |
| Money | One commission per booking, on the seat prices, at the rate of the day it was booked. The service fee of the passenger goes to the platform. A refund gives back its part |
| Privacy | Positions are stored only during the trip. A family link shows nothing before the start or after the end |
| Reviews | Only people who travelled together, once each, within 7 days after the trip. Nobody sees a review before both have written or the 7 days are over. What was written never changes, and the team can hide it |

### Settings in the admin dashboard

All are **suggested start values**, except the empty price limits, which follow from the decision that owners set the price.

| Setting | Start value |
|---|---|
| Commission | 10%, as for the vans |
| Cancellation | 72 hours or more before departure 100% back, 48 hours 80%, 12 hours 70%, later 50%, as for the vans |
| Lowest and highest seat price | Empty, so no limit |
| Service fee for passengers | LKR 0 for each booking |
| Payouts | Every Friday, as for the vans. Can differ for Car Sharing |
| Seat hold while paying | 8 minutes |
| Longest detour | 20 km |

Turning card or online bank payment on and off follows when a payment gateway is chosen.

## 4. Database migrations

Written when their base tables exist. They take the next free number at the moment of merging.

| Migration | Contents | Needs main phase |
|---|---|---|
| Shared additions | Product type and rule keys in `business_rules`. Built as `V6` | 3 |
| Approvals and opening | Legal and insurance approval, record of opening and closing. Built as `V5` | 1 |
| Registration | Owner profiles, car approvals. Built as `V11` | 5 |
| Trips | Plans, trips, stops, seats, and their place in the calendar `occupancies`. Built as `V14` | 7 and 8 |
| Bookings | Bookings, passengers, one ticket for each booking, seats of a booking, `cs_booking_id` in `payments` and `ledger_entries`. Built as `V21` | 9 |
| Offers | Offers and their steps, `offer_id` in bookings. Built as `V23`, closed by `V47`. The rows stay, because old bookings and money point to them | After bookings |
| Money | Money lines: commission and earnings of each booking, an account for service fees in the ledger. Built as `V26` | 12 |
| Payouts | `settlement_id` in the money lines, `service` in `payout_files`. Statements and transfers are the shared tables. Built as `V31` | 12 |
| Travel | Positions and family links, built as `V33`. Blocks, and shared cars in the help requests of the team, built as `V34`. Reviews, built as `V36`. Trips that the team stops, built as `V38`. Messages, built as `V42` | After bookings |

Changes to shared tables only add: two columns, wider lists of allowed values, and one new table. All 132 van rules pass with Car Sharing installed. Existing trips must be copied into the calendar once, if any exist when it is added.

Statements, payout runs and lists for the bank name their service, so Car Sharing earnings are paid and reported apart from van earnings.

## 5. API

All under `/api/v1/car-sharing`, for admins under `/api/v1/admin/car-sharing`. Owners see only their own data, and passengers only their own bookings. Requests that create something take an idempotency key.

| Who | Endpoints |
|---|---|
| Everyone | `GET /status` (built: is Car Sharing open), `GET /trips` (built: search), `GET /trips/{id}` (built), `GET /trips/{id}/owner` (built: the owner with the reviews, only while the trip is on sale), `GET /trips/{id}/photos/{view}` (built: the car without its plate), `POST /shared-trip` (built: follow a car with a link) |
| Passenger | `GET /trips/{id}/owner-photo`, `GET /bookings/{id}/photos/{photo}` (built) |
| Passenger | `GET` and `POST /trips/{id}/place-requests` (built) |
| Owner | `GET /owner/trips/{id}/place-requests`, `POST …/{asked}/accept` and `/refuse`, `POST /owner/trips/{id}/stops` (built) |
| Passenger | `GET` and `POST /bookings`, `GET /bookings/{id}`, `POST /bookings/{id}/cancel`, `GET /bookings/{id}/refunds`, `GET /bookings/{id}/tracking`, `GET`, `POST` and `DELETE /bookings/{id}/share` (built). Paying uses the shared `POST /api/v1/payments/initialize` with `service: CAR_SHARING` (built) |
| Passenger and owner | `GET` and `POST /bookings/{id}/review` (built) |
| Owner | `GET /owner/reviews` (built) |
| Admin | `GET /reviews`, `POST /reviews/{id}/hide` and `/show` (built) |
| Admin | `GET /trips`, `POST /trips/{id}/hide`, `/show` and `/cancel`, `GET /bookings`, `GET /bookings/{reference}` (built) |
| Passenger and owner | `GET` and `PUT /emergency-contact`, `POST /bookings/{id}/block`, `GET /blocks`, `DELETE /blocks/{personId}` (built). Reports and emergencies use the shared `POST /api/v1/help` and `/help/emergency`, with `carBookingId` or `carTripId` (built) |
| Owner | `GET /owner`, `POST /owner/submit`, `PUT /emergency-contact`, `POST /cars/{vehicleId}/submit` (built). The person, licence, bank account and car use the endpoints of companies, drivers and vehicles |
| Owner | `GET` and `POST /owner/trips`, `GET` and `PUT /owner/trips/{id}`, `POST /owner/trips/{id}/publish`, `/unpublish`, `/cancel`, `GET` and `PUT /owner/trips/{id}/seats`, `PUT /owner/trips/{id}/ladies-seats`, `/passengers`, `GET /owner/trip-choices` (built) |
| Owner | `GET` and `POST /owner/plans`, `GET` and `PUT /owner/plans/{id}`, `POST /owner/plans/{id}/end` (built) |
| Owner | `POST /owner/trips/{id}/start`, `/complete`, `/tickets`, `/bookings/{booking}/board`, `/location`, `GET /owner/trips/{id}/tracking` (built) |
| Owner | `GET /owner/earnings`, `/owner/payouts` and `/owner/payouts/{id}` (built) |
| Admin | `/opening`, `/approvals` and `/approvals/{id}/end`, `/owners` and `/cars` with `/{id}` and `/{id}/decision` (built). Reports and emergencies come with those of the vans in `/api/v1/admin/help` (built) |
| Admin | Prices and commission use the shared business rules page (built). Refunds use the shared admin endpoints, and payouts too, with `?service=CAR_SHARING` (built) |

Live positions reach passengers over the shared WebSocket.

## 6. Phases

| Phase | Backend | Screens | Can start |
|---|---|---|---|
| 1 Database and architecture | Tested design, module, price rules, admin settings | | **Done now.** Migrations follow with their base tables |
| 2 Registration and checks | Approvals and opening, owner, cars, admin approval | Owner and admin | **Done**, website and Android app |
| 3 Trips and search | Create, repeat, return trip, search by place and date | Owner and passenger | **Done**, website and Android app |
| 4 Seats and booking | Seat hold, booking, tickets, expiry | Passenger and owner | **Done** with a test payment, website and Android app |
| 5 Prices | Fixed price for each seat, checked by the server and the database | Passenger and owner | **Done**, website and Android app. Negotiation was built and then removed on 1 January 2027 |
| 6 Payment and payouts | Real payments, refunds, earnings, statements | All | Cancelling, refunds, commission, earnings and payouts are **done** in test mode. Real payments need a payment company |
| 7 Maps and tracking | Live position, family link, SOS | Passenger and owner | Starting, checking tickets, finishing, live position, family link and emergency button are **done**, website and Android app |
| 8 Dashboards | Earnings, reviews, history | Passenger and owner | Earnings, reviews, the owner page and the owner dashboard are **done**, website and Android app |
| 9 Admin | Everything in section 12 of the requirements | Admin | Grows with each phase, completed here |
| 10 Testing, security, deployment | Load, security, all scenarios | All | With main phases 16 and 17 |

Each phase ends with working APIs, stored data, connected screens in three languages and automated tests. The passenger screens go into the existing passenger apps, and the owner screens into the owner web app and the driver app.

### Reviews (V36)

- The 7 days are one time for both: until then people write, and from then on everybody sees what was written. So nobody can answer a bad review with another one. The number stands in the approved screen, so it is not a setting.
- Passengers rate the owner, not the driver, also when somebody else drives. A passenger who did not come and an owner cannot rate each other.
- The rating is the average of all reviews that can be seen, with one decimal. Hidden reviews do not count.
- Passengers see the rating of the owner in the search. Texts about passengers are seen only by that passenger and the team.
- Reviews show a first name and one letter, such as "Meena R."

### Contact between passenger and owner (`V42`)

- After payment the two can write to each other, and the passenger can call. The owner can call after the release. This lasts until the trip is over or the seats are given back. Before the payment there is nobody to write to.
- The phone number is shown for the same time as on the ticket. Messages stay readable for both, and nothing can be changed or deleted.
- When one blocks the other, nobody can write any more. The page then says the same as after the trip, so that a blocked person is not told.
- Each message makes a notification in the app. No text message is sent. The page looks for new messages every 5 seconds.
- Admins do not see the messages, because the approved pages do not show them. They stay in the database.

### Passenger details (V48)

- The owner of a shared car sees only numbers until the release, as for vans. The rules are Q1 to Q11 in the [requirements](../SRS/seat-reservation-and-full-van-hire.md).
- Before the release, a message or a request for another place comes from "Passenger". What passengers write in a message is shown as they wrote it.
- The passenger sees the phone number of the owner after payment, as before.

### Lists for the team (V38)

- An admin can take one trip off sale or cancel it, always with a reason that the owner reads. For a weekly trip this works for each day. To stop all trips of an owner, reject the owner or the car.
- A hidden trip takes no bookings. Seats that are already held can still be paid.
- When the team cancels, everybody gets everything back, passengers are told that Rydo cancelled, and it does not count against the owner on their page.
- A trip that nobody started stays under "Under way" until its owner finishes it or an admin cancels it.
- Drafts are not in the list, because the owner has not published them.
- The record of a booking joins the published price, the states of the booking and the money lines. It is read only.

### Left out of phase 4 on purpose

- The passenger sees the phone number of the owner after payment, and the owner that of the passenger after the release (V48). Messages came later, see below.

### Left out of phase 3 on purpose

- No filter for women drivers. The registration does not ask for the gender of a driver.

### Days and prices in the search

- Above the results stand the days with cars and the lowest price of each, for 30 days. Visitors see them without a login.
- A passenger can name a place on the way, and how many large bags must fit.

### One booking, for the team (`V53`)

- `CarBookingDesk` gives the admin page for all bookings what it needs about shared cars: the bookings of a passenger, their history, the refund and the cancellation.
- The refund follows the terms of the booking, or a percentage that the admin chooses. The admin confirms an amount, and the server refuses if it has changed since.
- The passenger and the owner are told. The owner learns the seats, not who sat there. The audit log keeps the admin, the amount and the reason.

### How the fixed price works (`V47`)

- The app sends the price that the passenger saw. If it is not the published price, nothing is booked and the passenger looks again. The server never takes a price from the app: the total is the published price times the seats.
- The price is fixed from the first time a trip is published (`V50`, `cs_trips.first_published_at`). The server has no way to change it, and the database refuses it. To sell at another price, the owner cancels the trip and writes a new one.
- A weekly trip can get a new price. It counts for the days that were not published yet.
- The owner can keep free seats for women on the page of the trip. Only a passenger who is stated as a woman can book them. As soon as such a seat is taken it looks like any other booked seat, so nobody learns the gender of the passenger.
- The old addresses for offers do not exist any more, and a test calls each of them.
- Offers that were open when `V47` ran have ended. An offer that a booking used stays as it was agreed, and that booking keeps its price.

### How cancelling works

- The passenger sees the refund before cancelling. If the free time ends in between, the server refuses and the new amount is shown.
- Before the free time ends, everything comes back, the service fee too. After that, the percentage of the cancellation rule applies to the whole amount. Nothing can be cancelled after the departure.
- When the owner cancels a trip, everybody gets everything back. The owner has to confirm this when seats are paid.
- The commission applies only to the part of the fare that the passenger does not get back.
- The seats are on sale again at once. The other side gets an SMS, once a provider is set up.
- Earnings are shown for each trip. They can be paid out only after the owner has finished the trip.

### The day of the trip (`V28`)

- Tickets can be checked from one hour before departure until the trip is finished, with the camera in the Android app or by name. One ticket is for all seats of a booking. A mistake can be taken back.
- The owner starts the trip from one hour before departure, when somebody has paid. From then on nobody can book or cancel, and whoever is still paying gets the money back.
- The owner finishes it after the departure and says who did not come. They get nothing back, the same as after a departure. Everybody else counts as having travelled, also without a checked ticket.
- Passengers get an SMS when the car starts and when the trip is finished, once a provider is set up.
- `CarTripCompleted` is published when a trip is finished.
- A trip that the owner forgot to finish stays at the top of the list with a reminder.

### Payouts to car owners (`V31`)

- They work like the payouts to companies: one statement on each payout day, one transfer to the approved bank account, a list for the bank, and an admin who records what the bank says.
- A booking joins a statement when the trip is finished, or the booking was cancelled, and the payment company has sent the money. The service fee of the passenger is not part of it.
- Payout days, smallest amount and approval by an admin are set for car owners on the business rules page. Without an own rule, the general one applies: every Friday, automatically.
- The car owner gets a notification in the app when the bank has confirmed the money.
- Vans and cars never share a statement or a list for the bank, also when one person has both. The admin has a page for each.
- An admin can hold the payouts of one owner, for example after a safety report (`V41`). Statements are still made, but no transfer is prepared, and one that is ready stays out of the list for the bank. What the bank already has cannot be held. The database refuses it too.
- The owner is told that the payouts wait and that we will get in touch, but not the reason, because it could lead to the person who reported something. The reason is only for admins. Each hold stays on record.

### Following a car live (`V33`)

- The phone of the owner sends its place from the start of the trip to its end, also while it is locked. The server and the database refuse a point outside this time. Points are deleted after 30 days (`TRACKING_KEEP_DAYS`).
- The place is seen by the owner, by passengers with a paid booking, and by whoever has their link. Whoever cancels sees nothing more.
- The link of a passenger ends with the trip, or at once when the passenger stops it. It shows the car, the number plate, the short name of the owner and the first name of the passenger, and no phone, payment or other passenger.
- The arrival time comes from the timetable and how late the car is. The kilometres left are the distance of the trip, by the part of the timetable that is left. Both are estimates until there is a map provider.
- Vans and cars have their own tables, addresses and links. They share the code for the live connection, the timetable and the drawn map.
- The app remembers the trip on the road in the phone, so it goes on after it was closed. The website shows the owner what the passengers see, but only the app sends the place.

### Another place to get on or off (`V43`)

- Before booking, a passenger can ask the owner to stop at another place, at most three times for a trip. The server works out where it fits on the way, and how many km and minutes it adds, by estimate. All places that the owner agreed to must stay within the longest detour of the trip.
- When the owner says yes, the place becomes a stop of the trip and everybody can book it. The times of the other stops stay, because passengers may have booked them.
- The owner can also add a stop to a trip on sale without being asked. The longest detour does not limit that.
- The approved screens show the question on the side of the owner only. The page where the passenger asks is an addition.

### Photos

- They are the photos of the registration, so an owner sends nothing twice.
- Everybody sees both sides and the inside of a car on sale. The front and the back show the number plate, so only a passenger who has paid sees the front, until the trip is over.
- People who are logged in see the face of the owner, and others the initials. The photo must have been approved.
- Passengers get a small copy that is drawn anew. It is turned upright and holds nothing of what the camera wrote into the file, such as the place.
- One photo loads at a time, because many people pay for each megabyte.

### Safety (`V34`)

- The first tap on the emergency button shows the numbers of the police and the ambulance. Calling, or the button below, alerts the team. Pressed again, it is the same emergency.
- The team has one list for vans and shared cars, so that no emergency is missed in a second one. It sees the traveller, the car, its owner, and the last place of the car. Every look at the place is written to the audit log, and it is possible only while the emergency is open.
- A traveller can name one emergency contact. This person gets an SMS with the car and the phone number of the traveller. If a passenger pressed the button, it also has a link to follow the car, which is made for this if there is none. SMS is pending until a provider is set up.
- After a paid booking the passenger can report the owner, and the owner the passenger. Only the team sees who reported somebody. It also sees how many reports there are about that person.
- People who blocked each other do not find or book trips together. It works in both directions and nobody is told. Paid seats stay booked, and a block can be taken back.
- From the report about a car owner, the team opens the page where the owner can be suspended.

### Complaints, reported people and the overview (`V44`, `V45`)

- After the trip an admin can send back all or a part of what the passenger paid, from the passenger's report. The owner pays it from the next payout, or the platform pays it. The commission stays. Both sides are told, and the record of the booking shows it. The database refuses a line without its refund.
- An owner who reports a passenger gets no refund, because the owner has paid nothing.
- The list of reported people shows the reasons, the number of reports and the warnings. A warning goes to the person and never says who wrote the report. It cannot be changed later.
- A blocked passenger keeps paid seats, but cannot book until an admin takes the block back. The passenger is told why. Car owners are suspended in their registration instead.
- "Car Sharing today" shows what waits in Car Sharing alone. The approved screen also names cars whose insurance has ended. That line is left out, because a trip can be published only when the papers are valid on its day, and the owner is warned before they end.
