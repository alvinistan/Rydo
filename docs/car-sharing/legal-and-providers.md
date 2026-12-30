# Car Sharing: law, payment and maps

Checked on 30 December 2026. This is a reading of published texts, not legal advice.

## 1. May a private car owner take money from passengers?

**Not confirmed.** I found no Sri Lankan rule that clearly allows it and none that names car sharing. Four points speak for caution:

| Point | What the source says | What it means for us |
|---|---|---|
| Revenue licence | A vehicle may not be used for a purpose that its revenue licence does not authorise ([Motor Traffic Act, section 45](https://lankalaw.net/wp-content/uploads/2025/03/Motor-Traffic-Consolidated-2024.pdf)) | Does the licence of a private car cover passengers who pay? Older texts of the Act had [separate classes](https://lawnet.gov.lk/?p=90169) for private cars and hiring cars. The 2024 consolidation shows only "motor car" in section 5 |
| Transport permit | Act No. 8 of 2025 defines transport services as carrying passengers between provinces for a fare, with a wide "any other" form. Providers must register once the Minister lists a service ([Act](https://lankalaw.net/wp-content/uploads/2025/09/08-2025_E.pdf)) | Jaffna to Colombo crosses provinces. The Commission said in January 2026 that it was drafting rules that include [hired cars](https://www.sundaytimes.lk/260104/news/dispute-between-tuk-tuks-and-app-based-vehicles-takes-nasty-turn-amidst-regulatory-vacuum-626470.html). I found no published result |
| Compulsory insurance | The policy need not cover passengers, unless they are carried for fee or reward or under an employment contract ([section 100, quoted by the Supreme Court](https://supremecourt.lk/wp-content/uploads/judgements/sc_appeal_7_2024.pdf)) | Passengers of a private car may have no cover at all |
| Private policies | The Insurance Ombudsman wrote in 2012 that an insurer is [not liable](https://ft.lk/columns/accidents-arising-from-personal-use-hiring-and-renting-of-motor-vehicles/4-103270) when a car insured for private use was on hire. Allianz sells carrying passengers for a fee as an [extra cover](https://www.allianz.lk/content/dam/onemarketing/azlk/wwwallianzlk/motor-insurance-policy-/Motor%20Insurance%20Policy%20(English).pdf) | The normal policy of an owner may not pay after an accident on a paid trip |

Not read: the definitions in section 240 of the Motor Traffic Act, because the published copies I could open were cut off before it.

Similar apps exist or existed: [UDIO](https://ft.lk/motor/Innovative-car-pooling-app-UDIO-goes-live/55-645554) took payments and 10% commission in 2017. That shows the idea was tried, not that it is legal.

### What the system does

- Car Sharing is closed. The project owner obtains the approvals, and an admin records one legal and one insurance approval, each with who gave it, the signed document and its dates. Only then can an admin open Car Sharing. The database refuses trips and bookings while it is closed. Uploading the document itself follows when file storage exists; until then the admin notes its number and where it is kept.
- Owners register a car with its normal vehicle insurance. The project owner decided on 30 December 2026 that no extra passenger cover is asked for. **The insurance approval for the whole service therefore has to answer whether these normal policies pay on a paid trip** (question 4).

### Questions for a lawyer and an insurer

1. May the owner of a private car take money from passengers, at a price for each seat that the owner sets? Which registration, revenue licence or permit is needed?
2. Does it matter whether that price is higher than the passenger's part of the journey's cost, or that the platform takes a commission of 10%?
3. Does Act No. 8 of 2025, or an order or regulation under it, cover the owner or the platform, on trips between provinces and within one?
4. Each car has its own normal vehicle insurance. Does it pay for injured passengers, and for the car, when the passengers paid for their seats? If not, what is needed so that it does?
5. Who is liable after an accident: owner, driver or platform?
6. What may the platform store about owners, passengers and their positions under the data protection law?

Also ask the National Transport Commission, the Department of Motor Traffic and one insurer for a written answer.

## 2. Payments

The research and the open questions for PayHere are in [Payments and payouts](../payments/payments-and-payouts.md). Car Sharing adds two:

- Does the gateway accept a platform that passes money on to **private persons** and not only companies?
- Is holding the money of passengers until the trip is finished allowed? This is already open for the vans.

Car Sharing uses the same gateway account and payout file. Its payments, commission and refunds carry their own booking reference, so reports can be separate. Online payment only; cash is not planned here.

## 3. Maps

| Provider | Route calculation | Map in the Android app | Map on the web |
|---|---|---|---|
| [Google](https://developers.google.com/maps/billing-and-pricing/pricing?hl=en_US) | 10,000 a month free, then USD 5 per 1,000 | Free | 10,000 a month free, then USD 7 per 1,000 |
| [Mapbox](https://www.mapbox.com/pricing/) | 100,000 a month free, then USD 2 per 1,000 | 25,000 users a month free, then USD 4 per 1,000 | 50,000 a month free, then USD 5 per 1,000 |

Main phase 7 chooses one provider for all services. **Before choosing, compare place search and travel times on real addresses in Jaffna and Colombo**, because I have not tested either. To keep the cost low, a route is calculated once when a trip is created and then stored. The driver's navigation opens the map app on the phone.
