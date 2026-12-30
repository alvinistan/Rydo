# Texts in English, Tamil and Sinhala

`messages/*.json` is the single source for the web and mobile apps. `messages/admin.*.json` holds the texts of the admin website, which the mobile apps do not need. Placeholders are written `{name}`.
After an edit run `pnpm generate:l10n`, which writes the files Flutter reads.

**The Tamil and Sinhala texts are drafts written by Claude. A native speaker has not reviewed them yet.**
