# Test plan

Updated in Phase 16.

| Level | Tool | Where | Runs against |
|---|---|---|---|
| Rules and helpers | JUnit | `backend/.../src/test` | Nothing |
| Module boundaries | Spring Modulith | `ModularityTest` | Compiled code |
| API and database | Spring Boot Test | `@IntegrationTest` classes | Real PostgreSQL and Redis |
| Database design | Python | `docs/database/design/verify_rules.py` | Real PostgreSQL, with simultaneous sessions |
| Web components | Vitest, Testing Library | `packages/web-core/test`, `apps/admin-web/test` | Simulated API |
| Texts | Node test runner | `packages/localization/scripts` | Message files |
| Mobile | Flutter test | `packages/mobile-core/test`, `apps/*-mobile/test` | Simulated API |
| Accessibility | axe, Playwright | `e2e/accessible.ts` | Every page where a browser test takes a picture or ends: WCAG 2.2 AA as far as a program can check it, and no sideways scrolling on a phone of 360 pixels |
| Accessibility of the apps | Flutter's accessibility rules | `packages/mobile-core/test/accessible.dart` | Every screen where an app test ends or that the language tests open: contrast, 48 by 48 to tap, names for screen readers |
| Load | `load/run.ts` | `load` | Real backend with 30,000 trips |
| Restore | `test-restore.sh` | `infrastructure/scripts` | The database that the browser tests filled |
| Known security problems | OSV-Scanner, `pnpm audit` | GitHub's checks | All libraries |
| Whole system | Playwright | `e2e` | Built web apps, real backend and database |

## Rules

- The database is never replaced by an in-memory one, because the protection of seats and assignments lives in PostgreSQL.
- Rules R1 to R17, H1 to H4, T1 to T8, M1 to M4, D1 to D9, F1 to F6, B1 to B3, V1 to V3 and P1 to P15 of the [requirements](../SRS/SRS.md) are tested through the API in the phase that builds them. Those about simultaneous actions are tested with simultaneous requests.
- A phase ends only when all tests pass in CI.

## Load test

It needs an empty database and is not part of GitHub's checks, because its times depend on the machine.

```bash
# 1. The server with the test settings of e2e/people.ts. All passengers of the test share one address.
LIMIT_ADDRESS=100000 APP_ENV=test TOKEN_SECRET=end-to-end-test-secret-32-characters DATA_KEY=end-to-end-test-data-key-32-characters \
  SMS_PROVIDER=file PAYMENT_PROVIDER=sandbox java -jar backend/van-marketplace-api/target/van-marketplace-api-0.1.0-SNAPSHOT.jar
# 2. A month of trips, then 60 seconds of work
psql postgresql://marketplace:marketplace@localhost/marketplace -f load/data.sql
LOAD_SECONDS=60 pnpm test:load
```

The results of 31 December 2026 are in the [report](../planning/phase-16-report.md).
