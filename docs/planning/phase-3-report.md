# Phase 3 report: login and business rules

30 December 2026. Not on GitHub yet: it follows after pull request 1 and Phase 2.

## Built

- **Login by SMS** for passengers, companies and drivers: a 6-digit code, and an account for each new number. In the passenger and company websites and in both Android apps
- **Staff login** for the admin website: email, password and an authenticator app
- **Sessions** that renew themselves, can be ended, and close when a stolen copy is used. Limits against guessing and against sending many messages
- **My account**: name, language for messages, signing out
- **Business rules** in the admin website: commission, cancelling, payouts, cash, moving passengers, refusals and price differences. Each change has a start date and keeps the name of the admin; plans can be cancelled; earlier rules stay (B1 and B3)
- Migrations V3 (roles, codes, sessions, second factor, limits) and V4 (business rules)
- API: 6 operations under `/auth`, 2 under `/me`, 3 under `/admin/business-rules`

## Tests, all run on this machine

| Check | Result |
|---|---|
| Backend on PostgreSQL 16 and Redis | 88 passed |
| Web components and texts | 33 passed |
| Browser tests with the real backend and database | 15 passed |
| Android code | 14 passed, analysis clean, both debug apps build |
| Mobile login code against the real backend, run once by hand | Passed |
| Database design rules | 132 passed |
| Migrated tables against the design | Identical, except the reference from rules to companies, which follows in Phase 4 |

The tests found two faults, both fixed: a suspended person got a general error in place of an explanation, and the API description gave a wrong answer code for signing out, which would have broken it in the Android apps.

GitHub's own checks have not run on this phase. The apps have not been tried on a real phone.

## Differences from the plan and the approved screens

- The staff login, "My account" and the website login were not drawn. They follow the style of the drawn screens.
- "How passengers can pay" shows only cash. Card and online bank follow with the payment gateway (Phase 12).
- "One company" is missing under "Who is it for?" until companies exist (Phase 4). The buttons "Register my van or company" and "My company added me as a driver" also follow there.
- The rule that a booking keeps its own rules (B2) is tested when bookings exist (Phase 11).

## Open

- **An SMS provider is needed before real people can log in.** Until then the server refuses to send codes, or writes them to a file for tests.
- More staff accounts can be added only in the database. A page for it is planned in Phase 4.
- A staff member who loses the authenticator app needs help from someone with database access.
- The Tamil and Sinhala texts are drafts by Claude and need a native speaker.

## Next

Phase 4: company and driver accounts, documents, bank account and the admin's review.
