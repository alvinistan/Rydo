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

- [ ] Company account: registration and verification
- [ ] Driver accounts with own login, documents, licence expiry
- [ ] Bank account check (P4, P5)
- [ ] Leave and availability
- [ ] Private uploads with type checks
- [ ] Admin review, suspension, history
- [ ] Scenarios 4 and 5
- [ ] Scenario 11: one owner cannot reach another's data (moved from Phase 3, because companies start here)
- [ ] Business rules for one company, and the database reference from rules to companies
- [ ] Admin page to add more staff

## Phase 5: Vehicles

- [ ] Registration from the catalogue
- [ ] Declared, document and verified capacity
- [ ] Versioned seat layout editor
- [ ] Features, photos, documents
- [ ] Verification workflow
- [ ] Scenarios 1 and 16

## Phase 6: Vehicle-driver assignment

- [ ] Main and backup drivers with dates (V3)
- [ ] Assignment history
- [ ] Eligible driver list
- [ ] A timetable for each van, overlap rules (V1)
- [ ] Owner and admin screens
- [ ] Scenarios 2, 3 and 12 at vehicle and service level

## Phase 7: Locations and routes

- [ ] Provinces, districts and the 18 seed places with checked coordinates
- [ ] Autocomplete in three languages
- [ ] Stops, pickup and drop-off points
- [ ] Routes, distance, travel time
- [ ] Map provider chosen on cost and licence

## Phase 8: Return trips

- [ ] Create, price, publish, cancel
- [ ] Trip driver and vehicle assignment
- [ ] Transfer notice before payment (P13)
- [ ] Search with every filter in the brief
- [ ] Seat inventory, holds, booking modes, mode lock
- [ ] Authorized reopening
- [ ] Seat Reservation section in the passenger apps
- [ ] Scenarios 2, 3 and 7
- [ ] Legal answer on permits received

## Phase 9: Daily services

- [ ] Schedules by weekday and date range
- [ ] Repeatable trip generation
- [ ] Ladies-designated seats
- [ ] Changes and cancellations that reach booked passengers
- [ ] Owner management and reports

## Phase 10: Private hire

- [ ] Requests and vehicle matching
- [ ] Quotes and acceptance
- [ ] Fixed and per-kilometre pricing
- [ ] Extra charges with passenger approval
- [ ] Full Van Hire section in the passenger apps
- [ ] Pausing and withdrawing unsold seat trips (H1 to H4)
- [ ] Scenario 13

## Phase 11: Booking engine

- [ ] Full booking flow with passengers and stops
- [ ] Idempotency keys
- [ ] Expiry, late payment, cancellation
- [ ] QR tickets and check-in API
- [ ] State histories
- [ ] Trips with few bookings, transfers to another trip (T1 to T8), and refusing them (F1 to F6)
- [ ] 50 simultaneous attempts through the API
- [ ] Scenarios 6, 7, 9 and 14

## Phase 12: Payments and finance

- [ ] Provider interface and sandbox adapter
- [ ] Signed, repeat-safe webhooks
- [ ] Cash due and collected
- [ ] Refunds, commission, ledger
- [ ] Gateway deposits matched with the bank account
- [ ] Payout statements and bank transfers (P1 to P12)
- [ ] Reconciliation
- [ ] Division of transferred bookings, difference policy (M1 to M4, D1 to D9), payout schedule
- [ ] Admin screens for commission, payments, refunds and payouts
- [ ] Scenarios 8 and 10

## Phase 13: Driver app

- [ ] Trips, acknowledgement, passenger list
- [ ] QR scanning, also with poor signal
- [ ] Start and complete trip
- [ ] Extra charges, issues, emergency support
- [ ] Earnings and history
- [ ] Final application IDs

## Phase 14: GPS and notifications

- [ ] Foreground location during trips only
- [ ] Live map over WebSocket
- [ ] Retention job
- [ ] In-app, push, email and SMS in three languages
- [ ] Messages to transferred customers, then transfers are switched on
- [ ] Scenario 15

## Phase 15: Frontend completion

- [ ] Every feature of Part 4 in each app
- [ ] Translations reviewed by native speakers
- [ ] Accessibility and responsive checks
- [ ] No dead buttons, no mock data

## Phase 16: Testing and security

- [ ] All 17 scenarios end to end
- [ ] Load targets of Part 20
- [ ] Security review
- [ ] Backup restored (scenario 17)
- [ ] Infrastructure sizes chosen from measurements

## Phase 17: AWS staging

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
