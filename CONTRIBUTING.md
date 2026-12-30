# Working on this repository

- Changes reach `main` through a pull request with passing checks.
- Database changes are new Flyway files, `V<number>__<name>.sql`. A merged migration is never edited. Dropping or rewriting data needs a plan in the pull request.
- A backend module calls only the modules listed in [modules.md](docs/architecture/modules.md). To change the list, edit `docs/database/design/modules.json` and the module's `package-info.java` together. A test compares them.
- After an API change, update the saved contract and the clients:

  ```bash
  cd backend/van-marketplace-api && mvn test -Dtest=ApiFoundationTest -Dopenapi.update=true
  cd ../.. && pnpm generate:api
  ```

- Texts shown to people live in `packages/localization/messages`, in English, Tamil and Sinhala. After editing, run `pnpm generate:l10n`.
- Percentages, fees, deadlines and schedules come from `business_rules`. Never write them in code.
- The brand name comes from configuration, the logo and icon from [brand](brand/README.md). Never write it in code.
- No secrets, real personal data or invented passenger capacities, also not in tests.
