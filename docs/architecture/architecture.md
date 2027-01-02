# Architecture

One backend, one database, five apps. The backend is a modular monolith: a single deployable service whose internal modules have enforced boundaries.

```mermaid
flowchart LR
  subgraph Clients
    PW[Passenger web]
    OW[Owner web]
    AW[Admin web]
    PM[Passenger Android]
    DM[Driver Android]
  end
  CF[Cloudflare<br/>DNS, CDN, WAF]
  subgraph AWS
    API[Spring Boot API<br/>REST and WebSocket]
    PG[(PostgreSQL<br/>PostGIS)]
    RD[(Redis)]
    S3[(S3<br/>private documents, photos)]
  end
  EXT[Payment, SMS, push,<br/>email, map providers]
  PW & OW & AW & PM & DM --> CF --> API
  API --> PG
  API --> RD
  API --> S3
  API <--> EXT
```

PostgreSQL holds every fact. Redis holds only what can be lost: caches and the latest GPS point. If Redis stops, bookings remain correct.

## Versions

| Part | Choice | Why |
|---|---|---|
| Backend | Java 21, Spring Boot 4.2, Maven | Java 21 is in the brief. 4.2 is the current release |
| Module rules | Spring Modulith 2.2 | Fails the build when a module reaches into another. Also stores events so that they survive a crash |
| Database | PostgreSQL 17 on RDS and in CI, 16 accepted for development | RDS offers 16, 17 and 18. The design uses nothing newer than 16 |
| Web | React 19, Vite 8, TypeScript 7, Tailwind 4, pnpm workspace | Three apps share the design system, API client and translations |
| Mobile | Flutter 3.50, a Dart workspace | Two apps share one core package |
| API client | Generated from `packages/api-client/openapi.json` for both TypeScript and Dart | The apps cannot drift from the backend unnoticed |

## Modules

The 26 modules from the brief plus `common` and `businessrules`. Ownership and allowed calls are in [modules.md](modules.md). The rules:

1. A module's public API is the types in its root package. Everything in sub-packages is internal.
2. Only the owning module writes to a table. Other modules call its service.
3. Calls go one way. In the other direction a module publishes an event, such as `BookingConfirmed`, `TripCancelled` or `PaymentSucceeded`.
4. Work that must succeed or fail together is a direct call in one transaction. Work that may follow, such as notifications, tickets and statistics, listens to events.
5. Exception: database triggers may enforce a rule across modules. They are a safety net behind the services.

Each module has the same layout:

```text
app.marketplace.bookings
├── BookingService.java, BookingConfirmed.java   public API and events
├── web/           controllers, request and response DTOs
├── domain/        entities, state machine, rules
└── persistence/   repositories, mappers
```

## Frontend structure

| Package | Role |
|---|---|
| `packages/api-client` | The saved API contract and the TypeScript client. A backend test fails when the contract is out of date |
| `packages/localization` | All texts in three languages. The source for web and mobile |
| `packages/design-system` | Colours, fonts and components for the web |
| `packages/shared-types` | Small types that several web packages need |
| `packages/web-core` | App shell, routing, languages and backend access of the three web apps |
| `packages/mobile-core` | The same for the two Flutter apps, with the generated Dart client |

`web-core` and `mobile-core` are additions to the structure in the brief. They keep the five apps from copying the same code.

## Protecting seats, modes and assignments

| Rule | Protection in PostgreSQL |
|---|---|
| One seat, one holder | One `trip_seats` row per seat, with space for one hold or one booking |
| Never above capacity | A check against the trip's seat count, which is checked against the vehicle's verified capacity when the trip is published |
| Seats or whole van, never both | The trip row is locked first. A whole-van hold needs every seat to be free |
| The mode stays locked after cancellation | `locked_mode` is set by the first confirmation. Clearing it needs a recorded authorization in the same transaction |
| No overlapping trips for a vehicle or a driver | Exclusion constraints on the occupied period, which includes turnaround time |
| A hire and a seat trip never share a van | The seat trip is paused before the hire takes the period, and only if it has no customer. The overlap constraint is the safety net |
| A confirmed price never changes | A trigger refuses any change to the price or origin of a booking |
| Transfers never overbook | Both trips are locked in a fixed order. Seats are freed and taken in one transaction, which is undone if one seat is missing |
| Rescheduling re-checks the driver | The assignment copies the trip's period through a cascading foreign key |

Every transaction takes locks in the same order: trip, driver, vehicle, seats, booking, payment. Services retry once on a deadlock or serialization error.

### Business terms

Commission, cancellation, payout, cash and transfer terms are rows in `business_rules` with a start and an end. Code asks the `businessrules` module for the rule at a moment and stores the id of the rule it used. Nothing falls back to a number in the code: without a rule, the feature is off.

`commissions` is the money trail of each booking. The first line takes the commission, once. A move adds lines that pay the receiving company its own price and hold any difference, and a refund adds one line. Lines are never edited, and a check at the end of each transaction compares their sums with the booking.

### Payouts

[Payments and payouts](../payments/payments-and-payouts.md) describes the way of the money. The platform collects, waits for the trip and for the gateway's deposit, then writes one statement per owner and pays it by bank transfer. Statements, bank accounts and transfers are guarded by triggers, so that money cannot leave twice, to a wrong account or before it has arrived.

### Booking states

```mermaid
stateDiagram-v2
  [*] --> PENDING_PAYMENT: seats held, fare fixed
  PENDING_PAYMENT --> CONFIRMED: payment verified, or cash booking accepted
  PENDING_PAYMENT --> EXPIRED: 8 minutes pass or payment fails
  EXPIRED --> CONFIRMED: late payment and the seats are still free
  CONFIRMED --> CANCELLED: passenger, owner or trip cancelled
  CONFIRMED --> COMPLETED: trip completed
  CONFIRMED --> NO_SHOW: not boarded
```

A late payment never claims a seat silently. The service tries the normal hold and confirm steps again for the same seats. If they or the mode are gone, the money is refunded in full and the passenger is told.

A hold past its expiry time counts as free at once, whether or not the cleanup job has run.

### Payment states

```mermaid
stateDiagram-v2
  [*] --> INITIATED
  INITIATED --> PENDING: provider session opened
  PENDING --> SUCCESS: signed webhook or reconciliation
  PENDING --> FAILED
  PENDING --> EXPIRED
  EXPIRED --> SUCCESS: late webhook
  SUCCESS --> REFUND_PENDING
  REFUND_PENDING --> PARTIALLY_REFUNDED
  REFUND_PENDING --> REFUNDED
  PARTIALLY_REFUNDED --> REFUND_PENDING
```

The browser's return from the payment page never changes a payment. Every movement of money is written to an append-only, double-entry ledger. Cash due is a separate record from cash collected.

## Security

- Access tokens last 15 minutes. Refresh tokens rotate, and reuse of an old one ends the session everywhere it was copied. Web apps keep the refresh token in an HttpOnly cookie, mobile apps in the system keystore. A copy that comes back within 30 seconds is accepted, because two tabs or a lost answer cause that too.
- A suspended account or an ended session keeps its current access token until it runs out, at most 15 minutes.
- SMS codes: 6 digits, 5 minutes, 5 attempts. At most 1 message a minute, 5 an hour and 10 a day per number, and 20 an hour per internet address. The counters are in PostgreSQL, so they also hold without Redis.
- Endpoints are denied unless opened explicitly. Every owner request is filtered by membership of that owner, inside the query.
- Staff log in with email, password and an authenticator app. A login by SMS never gives staff rights. Staff sessions end after 12 hours. The authenticator secrets are encrypted with `DATA_KEY`.
- The first admin comes from the server settings. Admins add colleagues on the staff page: it gives a link that works once within 2 days, with which the colleague chooses the password. Only a hash of the link is stored. Adding, a new link and removing need a fresh code from the authenticator app of the admin, and nobody can change the own access, so an admin always remains. Every member of staff is an admin for now; the roles SUPPORT and FINANCE have no rights yet.
- Login cookies are SameSite=Strict, and the endpoints that read them need the header `X-App`, so other websites cannot use them.
- Documents go to a private S3 bucket. Links are signed, short-lived and audited. File type is checked from content, not from the name.
- QR codes hold a random token. The database stores only its hash.
- GPS points are accepted only while the driver's assignment is on a trip, and are deleted after the configured retention period (`TRACKING_KEEP_DAYS`).
- Live pages open a WebSocket at `/api/v1/live` and send a ticket that is valid for one minute, because browsers cannot send the login with it. Each server reads the present state for its own viewers from the database every two seconds. Several servers need no connection to each other, and whoever may not look any more is disconnected at the next reading.
- A link for family carries its secret behind the `#`, so it never reaches a web server log. The database keeps only its fingerprint.
- Logs mask phone numbers, tokens and identity numbers.

## Environments

| | Development | Staging | Production |
|---|---|---|---|
| Runs on | The cloud development machine or a laptop, without Docker | AWS | AWS |
| Database | Local PostgreSQL | RDS, small | RDS with a standby and point-in-time recovery |
| Payments, SMS | Sandbox adapters | Provider sandboxes | Live |

The suggested AWS region is Mumbai (`ap-south-1`), the nearest to Sri Lanka by distance. Latency from Jaffna and Colombo is to be measured before the choice is final. Sizes are chosen after load tests in Phase 16.

## Decisions made in Phase 0

| Decision | Reason |
|---|---|
| Neutral code names: Java package `app.marketplace`, npm scope `@marketplace` | The brand is not final. The visible name, logo and domain come from configuration |
| Money is `NUMERIC(12,2)` in LKR | Exact, and readable in reports |
| Times are stored in UTC, schedules as Asia/Colombo wall-clock time | "11:00 PM daily" means local time |
| `trips` is one table for all three products | Overlap, tracking, tickets and reviews then work the same way for each |
| Vehicle and driver belong to one company, and only the company is paid | Decision of the project owner on 30 December 2026. Drivers have their own login but no bank account |
| Blocking any seat stops whole-van booking | A whole-van customer must get the whole van |
| Statuses are text with checks | Easier to extend without downtime than enum types |
| Readiness ignores Redis | An outage of the cache must not take the API offline. The full health answer still reports it |
| Terraform for AWS, in Phase 17 | Repeatable staging and production |
