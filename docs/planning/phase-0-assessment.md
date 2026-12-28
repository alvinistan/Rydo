# Phase 0 assessment

Checked on 28 December 2026.

## Summary

- The repository was empty: no commits, branches, issues or pull requests. Nothing exists to keep, move or migrate, so every feature in the brief is still to be built.
- The chosen stack works together. A throwaway Spring Boot service started against real PostgreSQL, PostGIS and Redis, and throwaway React and Flutter apps built and passed their checks.
- The database design is written and tested. All 34 checks of the critical rules passed on PostgreSQL 16, including 50 simultaneous attempts on one seat.
- Two legal questions can change the product and should go to a Sri Lankan lawyer now: permits for selling seats between provinces, and the data protection duties reported to start on 1 January 2027.

## Development environment

This is the cloud machine used for development, not a server.

| Item | Found | Result |
|---|---|---|
| Java | OpenJDK 21.0.13 | Ready |
| Maven / Gradle | 3.9.11 / 8.14.9 | Ready. Maven is used |
| Spring Boot | 4.2.1 is the current release and supports Java 17 to 27 | Started in 5 seconds with JPA, Flyway, PostGIS, Redis, OpenAPI and health checks |
| Node.js / pnpm | 22.24.0 / 10.28.0 | Ready |
| React | 19.3 with Vite 8, TypeScript 7.1, Tailwind 4.3 | Production build passed |
| PostgreSQL | 16.16 installed, not running | Started without problems |
| PostGIS | Missing | Installed 3.4.2 from the Ubuntu archive, works |
| Redis | 7.0.15 installed, not running | Started without problems |
| Flutter | Missing | Installed 3.50.4 (Dart 3.14.4). Analysis and the sample test passed with Riverpod, GoRouter, Dio, QR scanner, GPS and push packages added |
| Android SDK | Missing | **Not installed.** The network settings block `dl.google.com`, so no APK has been built yet |
| Docker | Client only, no running daemon | Not needed |
| AWS CLI, Terraform | Missing | Not needed before Phase 17 |

PostGIS and Flutter disappear with this machine. Phase 1 adds a setup script so that they are always present.

## Gap report

| Area | Exists | Missing |
|---|---|---|
| Backend, 26 modules | Nothing | Everything |
| Passenger, owner and admin web | Nothing | Everything |
| Passenger and driver Android apps | Nothing | Everything |
| Database | Design only, from this phase | Migrations, seed data |
| CI, environments, monitoring, backups | Nothing | Everything |
| Accounts with outside providers | None known | See the list below |

### Accounts and decisions needed from the owner of the project

| Needed | By phase |
|---|---|
| Legal advice on permits and data protection | Start now, answer before 8 |
| Android application IDs. They can never change after the first Play Store upload | 13 |
| SMS provider for OTP, with a registered sender name | 3 (a development sender is used until then) |
| Map provider choice and billing account | 7 |
| Payment gateway merchant account | 12 (sandbox adapter first) |
| Firebase project for push notifications | 14 |
| AWS and Cloudflare accounts, domain | 17 |
| Brand name and logo | Before 18 |
| Google Play developer account | Before 18 |

## Risks

### 1. Selling separate seats between provinces may need a permit (high)

The National Transport Commission Act bars using an omnibus to carry passengers at separate fares without a permit, and its definition of omnibus includes a dual purpose vehicle ([Act, sections 18 and 49](https://www.srilankalaw.lk/national-transport-commission-act/)). Act No. 8 of 2025 widened the Commission's role from buses to interprovincial road transport services and raised the penalties ([Act No. 8 of 2025](https://documents.gov.lk/view/acts/2025/6/08-2025_E.pdf)).

Jaffna to Colombo crosses provinces, so Return Trips and Daily Vans may both be affected. Whole-van hire looks less exposed, because passengers do not pay separate fares. This is a reading of the published text and not legal advice.

What the design does: a passenger permit is a document type on each vehicle, and the documents required before publishing are configurable per product. If the answer is unfavourable, private hire can launch first without rework.

### 2. Data protection duties start very soon (high)

Two compliance publishers report that Gazette 2498/16 of 22 July 2026 brings Parts I and III of the Personal Data Protection Act into force on 1 January 2027 ([wincore.lk](https://wincore.lk/blog/pdpa-obligations-sri-lanka-1-january-2027), [aicura.app](https://aicura.app/frameworks/sri-lanka-pdpa/)). They cover lawful basis, retention limits, security, breach notification, impact assessments for systematic monitoring, and transfers abroad. The [Data Protection Authority's page](https://www.dpa.gov.lk/est.php) still shows an older date of 18 March 2025. The gazette itself was not read, so a lawyer should confirm it.

AWS has no region in Sri Lanka, so hosting there is a transfer abroad. GPS tracking of drivers and identity documents are the most sensitive parts. No real personal data should be collected before this is settled.

### 3. Other risks

| Risk | Handling |
|---|---|
| The repository is public, so the design, and later the code, can be read by anyone | Make it private in GitHub settings. Secrets never go into Git either way |
| No payment gateway is confirmed. PayHere documents a sandbox and [partial refunds](https://support.payhere.lk/api-&-mobile-sdk/refund-api), but paying out to many owners is a separate question for any gateway | Provider interface plus sandbox in Phase 12. Payouts are recorded and made by bank transfer at first |
| Google Play requires new apps to target [Android 16, API level 36](https://developer.android.com/google/play/requirements/target-sdk), and reviews apps that use location in the background | Flutter 3.50.4 already targets 36. The driver app shares location only from a visible foreground service during a trip |
| Drivers lose signal on long routes | The driver app queues GPS points and scans, and sends them later |
| The brief is very large | Each phase ends with something that works and is tested |

## Conflicts in the brief and how they are resolved

The phase order stays as written. These points need a small adjustment inside the phases.

| Conflict | Resolution |
|---|---|
| Phase 2 has an admin catalogue screen, but login arrives in Phase 3 | Phase 1 denies every endpoint by default. Phase 2 tests admin access with signed test tokens. Nothing is put online before Phase 3 |
| Phases 8 and 9 include mode locking and passenger booking, but the booking engine is Phase 11 | Seats, holds and mode locking are built in Phase 8, because locking cannot be tested without them. Phase 11 adds passenger details, tickets, cancellation, expiry jobs and the full load tests. Passenger booking for daily vans works end to end from Phase 11 |
| QR tickets are in Phase 11 and the driver's scanner is in Phase 13 | Ticket checking is an API with tests in Phase 11. The scanner uses it in Phase 13 |
| Vehicle categories overlap (4 seats fits two, 5 to 8 fits several) and stop at 16 seats | The category is chosen and checked against its range, never calculated. Larger vehicles need a new category later |
| "Toyota Dolphin", "Hiace" and "Hiace KDH" are listed as separate models | The names people use are stored as searchable aliases. Whether they stay separate in the catalogue is decided with the seed data in Phase 2 |
| Two passengers could share one seat on different parts of a route | A seat is sold for the whole trip. Selling by segment is not in the brief and would change the inventory design |

## What was tested, exactly

| Test | Result |
|---|---|
| `docs/database/design/verify_rules.py` on PostgreSQL 16.16 | 34 passed, 0 failed |
| `docs/database/design/generate_docs.py`, which also checks module boundaries | 67 tables, 135 foreign keys, no circles |
| Spring Boot 4.2.1 test service: build, migration, PostGIS query, Redis, health, OpenAPI | Passed |
| React test app: type check and production build | Passed |
| Flutter test app: analysis and sample test | Passed |
| Android APK build | **Not run**, Android SDK unavailable |

The three test apps were throwaway and are not in the repository. Of the 17 mandatory scenarios in the brief, the database part of 1 to 10 and 12 to 16 is covered. For 11 only the rule against mixing owners' drivers is covered; access control is application code from Phase 3. Scenario 17, restoring a backup, belongs to Phase 16. Every scenario is tested again through the real API when its phase is built.
