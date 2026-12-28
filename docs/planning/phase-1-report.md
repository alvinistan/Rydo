# Phase 1 report

28 December 2026. **The foundation is built. Phase 1 is not closed**, because the automated checks have not run on GitHub and no Android app file has been built yet.

## Built

- **Backend:** Spring Boot service with 27 modules whose boundaries are enforced, first database migration, one error format, request ids, masked JSON logs, health checks, API documentation, audit store. Every endpoint is closed unless opened explicitly.
- **Web:** passenger, owner and admin apps with a shared shell, design system and generated API client.
- **Mobile:** passenger and driver apps with a shared core, bundled fonts and a generated API client.
- **All five apps:** English, Tamil and Sinhala, brand name from the backend, live connection status, error and not-found pages.
- **Tooling:** setup script for development machines, CI workflow, weekly dependency updates.

| | |
|---|---|
| Migration | `V1__foundation.sql`: `users`, `system_settings`, `idempotency_keys`, `audit_logs` |
| API | `GET /api/v1/config`, `GET /api/v1/openapi.json`, `/api/v1/docs/ui`, `GET /actuator/health` with `/liveness` and `/readiness` |
| Main folders | `backend/van-marketplace-api`, `apps/*`, `packages/*`, `e2e`, `infrastructure/scripts`, `.github/workflows` |

## Tested

Run on the development machine from a fresh copy of the repository, with PostgreSQL 16 and Redis 7.

| Check | Result |
|---|---|
| Backend tests | 32 passed |
| Web component and text tests | 8 and 3 passed |
| Browser tests of the three web apps against the real backend | 8 passed |
| Mobile tests | 8 passed |
| Database design rules | 34 passed |
| Lint, types, Dart analysis, known vulnerabilities in web packages | No findings |
| A deliberate forbidden call between modules | Refused by the build, as intended |
| Redis stopped | API stays ready, full health answer reports the fault |
| Driver app compiled for a browser, against the real backend | Connected, all three languages display correctly |

**Not tested:** the CI workflow, PostgreSQL 17, the secret scan, and Android builds. The development machine cannot download the Android SDK, and the repository has not accepted a push.

## Changes from the plan

| Plan | Done instead |
|---|---|
| One pull request per batch | One commit per batch, because GitHub refused the push |
| Web and mobile code repeated per app | Two extra packages, `web-core` and `mobile-core` |
| | First versions of the requirements, test plan and UI specification, as listed in the implementation checklist |

## Open

1. Give Claude access to the GitHub repository. Then the code is pushed and CI runs, including both Android builds.
2. Fix whatever CI finds.
3. Have a native speaker review the Tamil and Sinhala texts.

## Known risks

- The legal questions in the [Phase 0 assessment](phase-0-assessment.md) are unanswered.
- The Android application IDs are placeholders.

## Next

Phase 2, the vehicle catalogue, after 1 and 2 are done.
