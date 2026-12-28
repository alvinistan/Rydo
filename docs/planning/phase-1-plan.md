# Phase 1 plan: foundation

**Goal:** every app and the backend start, talk to each other, and are built and tested automatically on each change. No business features.

**Starts after:** approval of Phase 0. The approval also covers creating the `main` branch from the Phase 0 commit, so that later work arrives as pull requests.

## Batches

Each batch is one pull request.

### 1. Repository and backend

- Root files: `.gitignore`, `.editorconfig`, `pnpm-workspace.yaml`, `CONTRIBUTING.md`.
- `backend/van-marketplace-api`: Spring Boot 4.2, Java 21, the 27 module packages, Spring Modulith boundary test.
- Flyway migration `V1`: extensions, `system_settings`, `audit_logs`, `idempotency_keys`, and the `users` table they refer to.
- Structured error responses, request ids, JSON logs with masking.
- Security that denies by default. Health and API documentation are the only open endpoints.
- Health checks for PostgreSQL and Redis, OpenAPI at `/api/v1/openapi.json`.
- Public `GET /api/v1/config` with the brand name, languages and currency.

### 2. Automation

- GitHub Actions: backend tests on PostgreSQL 17 with PostGIS and Redis, module boundary check, database design check.
- Dependency and secret scanning.
- `infrastructure/scripts/setup-dev.sh`: installs PostGIS and Flutter, starts PostgreSQL and Redis, creates the development database.

### 3. Web

- `apps/passenger-web`, `apps/owner-web`, `apps/admin-web` on Vite, each with routing, an error page and a loading state.
- `packages/design-system`: brand colours, Inter and Noto Sans fonts for Tamil and Sinhala, first components.
- `packages/api-client`: generated from the OpenAPI file. `packages/shared-types`, `packages/localization` with Tamil, Sinhala and English.
- Each app shows its real navigation shell and live backend status. Menu items appear only when their feature exists, so there are no dead buttons.

### 4. Mobile

- `apps/passenger-mobile`, `apps/driver-mobile` on Flutter, sharing a core package for theme, translations, API access and secure storage.
- Android debug builds in GitHub Actions.
- Placeholder application IDs, clearly marked. They must be final before the first Play Store upload.

### 5. Finish

- End-to-end check: database to backend to each app.
- README with exact commands, updated architecture, Phase 1 report.

## Done when

| Check | How |
|---|---|
| Backend starts on an empty database and migrates it | CI |
| A forbidden call between modules fails the build | A test with a deliberate violation, removed afterwards |
| Unknown and protected endpoints refuse anonymous access | API tests |
| Three web apps build, pass tests and show backend status | CI and browser tests |
| Two Android debug APKs build | CI |
| All three languages display with the right fonts | Browser and widget tests |
| Changing the brand name in configuration changes it in every app | Test |

## Needed from the project owner

- Approval of Phase 0.
- Preferably, make the repository private. GitHub limits free build minutes on private repositories, so check the plan's allowance.
- Optionally, allow `dl.google.com` in the cloud environment's network settings. Without it Android builds run only in GitHub Actions.

## Not in Phase 1

Login, catalogue, any business table beyond those listed, AWS, real payment or SMS providers.

## Risks

| Risk | Handling |
|---|---|
| Spring Boot 4.2 and TypeScript 7 are recent, and some libraries may lag | The main ones were tried together in Phase 0. Step back one version if a blocker appears |
| CI uses PostgreSQL 17 and development 16 | CI decides. The design uses only features present in 16 |
| Translations in Tamil and Sinhala need a native speaker | Marked as drafts until reviewed |
