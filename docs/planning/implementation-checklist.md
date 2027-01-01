# Implementation checklist

Phases run in this order. A phase is done when its items are ticked, its tests pass in CI, its documents are updated and no critical defect is open. Scenario numbers refer to the mandatory scenarios in Part 20 of the brief.

## Phase 0: Audit and planning

- [x] Inspect repository and environment
- [x] Test the stack together
- [x] Assessment and gap report
- [x] Architecture and module boundaries
- [x] Database ERD, dictionary, tested rules
- [x] Phase 1 plan
- [x] Approval (28 December 2026)

## Phase 1: Foundation

- [x] Backend skeleton with enforced modules
- [x] First migration, health, logging, OpenAPI
- [x] CI for backend, web and Android
- [x] Android debug APKs built
- [ ] Tamil and Sinhala texts reviewed by a native speaker
- [x] Three web app shells and shared packages
- [x] Two Flutter app shells and shared core
- [x] Configurable brand, three languages

## Phase 2: Vehicle catalogue

- [x] Brands, models, variants, categories, features
- [x] Seed data from the brief, uncertain capacity marked unknown
- [x] Custom Z model code checked: left unverified
- [x] Catalogue APIs
- [x] Admin catalogue screens
- [x] Tests that no capacity is invented or copied to a vehicle

## Phase 3: Authentication

- [x] OTP with rate limits, password login
- [x] Access and rotating refresh tokens
- [x] Roles, and access to the own account only
- [x] Second factor for admins
- [x] Registration and login in all five apps
- [x] Business rules with dates, and their admin screen (B1 to B3)

## Phase 4: Owners and drivers

- [x] Company account: registration and verification
- [x] Driver accounts with own login, documents, licence expiry
- [x] Bank account check (P4, P5)
- [x] Leave and availability
- [x] Private uploads with type checks
- [x] Admin review, suspension, history
- [x] Scenarios 4 and 5
- [x] Scenario 11: one owner cannot reach another's data (moved from Phase 3, because companies start here)
- [ ] Business rules for one company, and the database reference from rules to companies (not yet)
- [ ] Admin page to add more staff (not yet)

## Phase 5: Vehicles

- [x] Registration from the catalogue
- [x] Declared, document and verified capacity
- [x] Versioned seat layout editor
- [x] Features, photos, documents
- [x] Verification workflow
- [x] Scenarios 1 and 16

## Phase 6: Vehicle-driver assignment

- [x] Main and backup drivers with dates (V3)
- [x] Assignment history
- [ ] Eligible driver list (comes with trips, which need the times)
- [ ] A timetable for each van, overlap rules (V1) (comes with trips)
- [x] Owner and admin screens
- [ ] Scenarios 2, 3 and 12 at vehicle and service level (12 is tested; 2 and 3 are tested for the main driver of a van, for trips they follow with trips)

## Phase 7: Locations and routes

- [x] Provinces, districts, 79 towns with the 18 seed places, airports and bus stands
- [ ] 16 estimated positions checked on a map by an admin (marked "To check" in the admin website)
- [x] Autocomplete in three languages
- [x] Stops of a company: API. The page comes with trip creation
- [x] Routes, distance, travel time. Estimated until an admin enters the real values
- [ ] Map provider chosen on cost and licence

## Phase 8: Return trips

- [x] Create, price, publish, cancel
- [x] Trip driver and vehicle assignment
- [x] Transfer notice before payment (P13)
- [ ] Search with every filter in the brief
- [x] Seat inventory, holds, booking modes, mode lock
- [ ] Authorized reopening
- [ ] Seat Reservation section in the passenger apps
- [x] Scenarios 2, 3 and 7
- [ ] Legal answer on permits received

## Phase 9: Daily services

- [x] Schedules by weekday and date range
- [x] Repeatable trip generation
- [x] Ladies-designated seats
- [x] Changes and cancellations that reach booked passengers
- [ ] Owner management and reports

## Phase 10: Private hire

- [x] Requests and vehicle matching
- [x] Quotes and acceptance
- [x] Fixed prices
- [ ] Per-kilometre pricing and a minimum fare: in the first brief, but not in the approved screens
- [x] Extra charges with passenger approval. The driver app gets its own form with its trip pages
- [x] Full Van Hire section in the passenger apps
- [x] Pausing and withdrawing unsold seat trips (H1 to H4)
- [x] Scenario 13

## Phase 11: Booking engine

- [x] Full booking flow with passengers and stops
- [x] Idempotency keys
- [x] Expiry, late payment, cancellation
- [ ] QR tickets and check-in API
- [ ] State histories
- [x] Trips with few bookings, transfers to another trip (T1 to T8), and refusing them (F1 to F6)
- [x] 50 simultaneous attempts through the API
- [ ] Scenarios 6, 7, 9 and 14

## Phase 12: Payments and finance

- [x] Provider interface and sandbox adapter
- [x] Signed, repeat-safe webhooks
- [x] Cash due and collected
- [x] Refunds, commission, ledger
- [x] Gateway deposits matched with the bank account
- [x] Payout statements and bank transfers (P1 to P12)
- [x] Reconciliation
- [x] Division of transferred bookings, difference policy (M1 to M4, D1 to D9)
- [x] Payout schedule
- [x] Admin screens for commission, payments, refunds and payouts
- [x] Scenarios 8 and 10

## Phase 13: Driver app

- [x] Trips, acknowledgement, passenger list
- [ ] QR scanning, also with poor signal
- [x] Start and complete trip
- [x] Issues, emergency support
- [ ] Extra charges
- [x] Cash from passengers
- [x] Earnings and history
- [ ] Final application IDs

## Phase 14: GPS and notifications

- [x] Foreground location during trips only
- [x] Live map over WebSocket
- [x] Retention job
- [x] Notifications in the apps and websites, in three languages
- [ ] SMS in three languages: written and sent through a test sender, waits for an SMS company
- [ ] Push: waits for a Firebase account of the project owner
- [ ] Email: waits for an email service
- [x] Messages to transferred customers
- [ ] Transfers are switched on: waits for the SMS company and real refunds
- [ ] Scenario 15

## Phase 15: Frontend completion

- [ ] Every feature of Part 4 in each app
- [ ] Translations reviewed by native speakers
- [x] Accessibility and responsive checks of the websites, repeated by every browser test (`e2e/accessible.ts`). Not yet of the Android apps
- [ ] No dead buttons, no mock data

## Phase 16: Testing and security

- [x] All 17 scenarios tested through the API, the booking journeys also in a browser ([report](phase-16-report.md))
- [x] Load targets of Part 20
- [x] Security review
- [x] Backup restored (scenario 17)
- [x] Infrastructure sizes chosen from measurements: two processors and 4 GB
- [ ] Real phones

## Phase 17: AWS staging

- [x] Setup files for a private test server on one machine (`infrastructure/test-server`), tried without AWS
- [ ] Test server on AWS: asked for by the owner on 1 January 2027. Only free credits may pay for it. Waits for the check of the credits and the yes of the owner
- [ ] Terraform for network, RDS, Redis, S3, compute
- [ ] Cloudflare
- [ ] Deployment pipeline with rollback
- [ ] Monitoring, alerts, backups
- [ ] Health checked after deployment

## Phase 18: Pilot

- [ ] Jaffna, Colombo and the airport
- [ ] Legal, insurance and data protection sign-off
- [ ] Real owners, vehicles and drivers verified
- [ ] Gateway and bank contracts signed, Central Bank and VAT questions answered
- [ ] Live payments, refunds and payouts
- [ ] Pilot criteria agreed and measured

## Documents from Part 24

| Document | First version in phase |
|---|---|
| Architecture, ERD, data dictionary | 0 (done) |
| Booking and payment state machines | 0 (in the architecture document), detailed in 11 and 12 |
| API specification and OpenAPI | 1, then every phase |
| SRS | 1, then extended by each phase |
| UI/UX specification | 1 |
| Vehicle master catalogue | 2 |
| Security documentation | 3 |
| Vehicle verification workflow | 5 |
| Payments and payouts | 12 (design done) |
| Driver assignment specification | 6 |
| Test plan | 1, completed in 16 |
| AWS deployment, backup and recovery guides | 17 |
| Operations manual, passenger, driver, owner and admin guides | 15 to 18 |
