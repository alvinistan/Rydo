# Sri Lankan vehicle marketplace

A marketplace for return-trip seats, daily van services and private van hire in Sri Lanka. "Rydo" is the repository's working name only. The public brand, logo and domain are configuration.

**Status:** Registration, Seat Reservation, Full Van Hire, moving passengers, cancelling, refunds, cash to the driver and payouts to companies work in test mode. Maps are not built yet, and no payment or SMS company is connected. [Development progress](DEVELOPMENT_PROGRESS.md) has the state of every part.

| Read this | For |
|---|---|
| [Phase 0 assessment](docs/planning/phase-0-assessment.md) | What was found, gaps, risks, conflicts in the brief |
| [Architecture](docs/architecture/architecture.md) | System shape, booking and payment rules, decisions |
| [Backend modules](docs/architecture/modules.md) | Module boundaries and allowed dependencies |
| [Database ERD](docs/database/erd.md) and [data dictionary](docs/database/data-dictionary.md) | The database design |
| [Phase 1 report](docs/planning/phase-1-report.md) and [plan](docs/planning/phase-1-plan.md) | What was built, tested and left open |
| [Vehicle catalogue](docs/vehicle-catalogue/vehicle-catalogue.md) | Its rules, starting data and API |
| [Requirements](docs/SRS/SRS.md), [booking and business rules](docs/SRS/seat-reservation-and-full-van-hire.md), [payments and payouts](docs/payments/payments-and-payouts.md), [test plan](docs/testing/test-plan.md), [UI specification](docs/ui-ux/ui-specification.md) | What the product must do and how it is checked |
| [Car Sharing plan](docs/car-sharing/plan.md), and its [law, payment and map research](docs/car-sharing/legal-and-providers.md) | The third booking service |
| [Contributing](CONTRIBUTING.md) | Working rules |
| [Implementation checklist](docs/planning/implementation-checklist.md) | All phases |

## Run it

On Ubuntu 24.04 with Java 21, Maven, Node.js 22 and pnpm. Docker is not needed.

```bash
./infrastructure/scripts/setup-dev.sh        # PostGIS, Redis, databases, Flutter
export PATH="$PATH:/opt/flutter/bin"
pnpm install
flutter pub get
```

Backend, on http://localhost:8080:

```bash
cd backend/van-marketplace-api
APP_ENV=development API_DOCS_ENABLED=true mvn spring-boot:run
```

Without `APP_ENV` the server counts as production and refuses to start with development settings. The API documentation is at http://localhost:8080/api/v1/docs/ui. Access tokens need `TOKEN_SECRET`, at least 32 characters; without it they stop working at each restart. Settings and their defaults are in `src/main/resources/application.yml`. Papers and photos are stored encrypted with `DATA_KEY` in the folder `FILES_DIRECTORY`; a production server refuses to start without that folder or with one under `/tmp`. Payouts run on the payout day from noon in Sri Lanka; `PAYOUT_HOUR` changes the hour. `WEBSITE_URL` is the address of the passenger website in links that people send to each other. During a trip the phone of the driver sends its place every `TRACKING_SECONDS` (10), and the server deletes the points after `TRACKING_KEEP_DAYS` (30). Notifications are deleted after `NOTIFICATIONS_KEEP_DAYS` (180). A proxy in front of the server must let WebSocket connections to `/api/v1/live` through.

To log in on a development machine, start the backend like this. SMS messages are then written to `/tmp/marketplace-sms.log` and not sent. The admin website asks for the email and password below, and shows a code to set up an authenticator app.

```bash
APP_ENV=development SMS_PROVIDER=file DATA_KEY=any-text-with-at-least-32-characters \
FIRST_ADMIN_EMAIL=you@example.com FIRST_ADMIN_PASSWORD=choose-at-least-12-characters \
java -jar target/van-marketplace-api-0.1.0-SNAPSHOT.jar
```

 Use a UTF-8 locale such as `LANG=C.UTF-8` if a setting contains Tamil or Sinhala.

Web apps, each in its own terminal:

```bash
pnpm --filter @marketplace/passenger-web dev   # http://localhost:5173
pnpm --filter @marketplace/owner-web dev       # http://localhost:5174
pnpm --filter @marketplace/admin-web dev       # http://localhost:5175
```

Android apps. This needs the Android SDK. The default address works from the emulator; a real phone needs the computer's address:

```bash
cd apps/passenger-mobile                       # or apps/driver-mobile
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080
```

## Test it

```bash
(cd backend/van-marketplace-api && mvn verify)
pnpm lint && pnpm typecheck && pnpm test && pnpm build
pnpm exec playwright install chromium && pnpm test:e2e      # needs the two builds above
flutter analyze
for d in packages/mobile-core apps/passenger-mobile apps/driver-mobile; do (cd $d && flutter test); done
```

## Check the database design

Needs PostgreSQL 16 or later with PostGIS, and Python 3.

```bash
pip install 'psycopg[binary]'
createdb design_check
python3 docs/database/design/verify_rules.py "dbname=design_check"     # loads schema.sql, then tests the rules
createdb car_sharing_check
python3 docs/database/design/verify_car_sharing.py "dbname=car_sharing_check"  # the same for Car Sharing
python3 docs/database/design/generate_docs.py "dbname=car_sharing_check"       # rebuilds the ERD, dictionary and module table
```

The database user must be allowed to create the `postgis` and `btree_gist` extensions.
