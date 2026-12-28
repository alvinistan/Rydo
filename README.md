# Sri Lankan vehicle marketplace

A marketplace for return-trip seats, daily van services and private van hire in Sri Lanka. "Rydo" is the repository's working name only. The public brand, logo and domain are configuration.

**Status:** Phase 0 (audit and planning) is written and waiting for approval. There is no application code yet.

| Read this | For |
|---|---|
| [Phase 0 assessment](docs/planning/phase-0-assessment.md) | What was found, gaps, risks, conflicts in the brief |
| [Architecture](docs/architecture/architecture.md) | System shape, booking and payment rules, decisions |
| [Backend modules](docs/architecture/modules.md) | Module boundaries and allowed dependencies |
| [Database ERD](docs/database/erd.md) and [data dictionary](docs/database/data-dictionary.md) | The database design |
| [Phase 1 plan](docs/planning/phase-1-plan.md) | What gets built next |
| [Implementation checklist](docs/planning/implementation-checklist.md) | All phases |

## Check the database design

Needs PostgreSQL 16 or later with PostGIS, and Python 3.

```bash
pip install 'psycopg[binary]'
createdb design_check
python3 docs/database/design/verify_rules.py "dbname=design_check"     # loads schema.sql, then tests the rules
python3 docs/database/design/generate_docs.py "dbname=design_check"    # rebuilds the ERD, dictionary and module table
```

The database user must be allowed to create the `postgis` and `btree_gist` extensions.
