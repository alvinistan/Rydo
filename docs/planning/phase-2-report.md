# Phase 2 report: vehicle catalogue

30 December 2026. Not on GitHub yet: it follows after pull request 1 is merged.

## Built

- Five catalogue tables with the starting data (migration V2), including the car models and features for Car Sharing
- 5 public and 11 admin API operations, see [the catalogue document](../vehicle-catalogue/vehicle-catalogue.md)
- Admin website: vehicle catalogue with search, adding, changing and switching off, in three languages
- Admin and company websites have the side menu of the approved screens
- The backend checks signed access tokens and the admin role. `TOKEN_SECRET` signs them

## Tests, all run on this machine

| Check | Result |
|---|---|
| Backend on PostgreSQL 16 and Redis | 53 passed |
| Web components and texts | 20 passed |
| Browser tests with the real backend and database | 11 passed |
| Android code after the API update | 8 passed, analysis clean |
| Database design rules | 132 passed |
| Tables made by the migrations against the design | Identical |

The browser test found one real fault: changing a variant failed in the running backend, although the first backend tests passed. It is fixed, and the backend tests now catch it.

GitHub's own checks have not run on this phase. Android app files were not rebuilt.

## Differences from the approved screen

- "Vehicles listed" is left out until vehicles exist (Phase 5).
- Brands, categories and features have their own parts of the page. The design shows only models.
- Added to the database design: Tamil and Sinhala names for categories and features, switching off categories, and a required source for seat numbers and confirmed codes.

## Open

- **Nobody can open the admin page yet.** It needs an admin login, which is Phase 3. Until then only tests can reach it.
- The Tamil and Sinhala texts are drafts by Claude and need a native speaker.
- The Custom Z model code is not confirmed.

## Next

Phase 3: login with a code by SMS, roles and the four kinds of account. It also brings the admin business rules.
