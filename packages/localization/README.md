# Texts in English, Tamil and Sinhala

`messages/*.json` is the single source for the web and mobile apps. `messages/admin.*.json` and `messages/owner.*.json` hold the texts of the admin and company websites, and `messages/car-sharing.*.json` those of Car Sharing. The mobile apps get all of them except the admin texts. Placeholders are written `{name}`.
After an edit run `pnpm generate:l10n`, which writes the files Flutter reads.

**The Tamil and Sinhala texts are drafts written by Claude. A native speaker has not reviewed them yet.**
