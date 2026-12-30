# Test plan

First version, Phase 1.

| Level | Tool | Where | Runs against |
|---|---|---|---|
| Rules and helpers | JUnit | `backend/.../src/test` | Nothing |
| Module boundaries | Spring Modulith | `ModularityTest` | Compiled code |
| API and database | Spring Boot Test | `@IntegrationTest` classes | Real PostgreSQL and Redis |
| Database design | Python | `docs/database/design/verify_rules.py` | Real PostgreSQL, with simultaneous sessions |
| Web components | Vitest, Testing Library | `packages/web-core/test`, `apps/admin-web/test` | Simulated API |
| Texts | Node test runner | `packages/localization/scripts` | Message files |
| Mobile | Flutter test | `packages/mobile-core/test`, `apps/*-mobile/test` | Simulated API |
| Whole system | Playwright | `e2e` | Built web apps, real backend and database |

## Rules

- The database is never replaced by an in-memory one, because the protection of seats and assignments lives in PostgreSQL.
- Rules R1 to R17, H1 to H4, T1 to T8, M1 to M4, D1 to D9, F1 to F6, B1 to B3, V1 to V3 and P1 to P15 of the [requirements](../SRS/SRS.md) are tested through the API in the phase that builds them. Those about simultaneous actions are tested with simultaneous requests.
- A phase ends only when all tests pass in CI.
- Load, security and restore tests follow in Phase 16.
