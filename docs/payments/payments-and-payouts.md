# Payments and payouts

Design for the project owner's requirements of 30 December 2026 (second and third message). The database part is written and tested. The application code follows in the phases in section 8. Nothing is connected to a real gateway or bank yet.

## 1. How PickMe and Uber do it

| Topic | Uber | PickMe | What we take over |
|---|---|---|---|
| Who collects | The app takes card payments. Cash goes to the driver ([Uber](https://www.uber.com/lk/en/blog/cashincmb/)) | Cash is the default, cards and QR are accepted ([PickMe](https://pickme.lk/support/)) | The platform collects online. Cash is a setting, off at first |
| Commission | 15% on three-wheelers, 2022 ([Sunday Times](https://www.sundaytimes.lk/220109/news/taxi-hailing-apps-whos-taking-whom-for-a-ride-468512.html)) | 12% on three-wheelers, 2022 (same article). Company revenue was about 10% of all trip and order value in 2025/26 ([analysis](https://inwestout.com/research/pickme/)) | Percentage per booking, set by the admin. Start: 10% |
| Paying drivers | Weekly for card trips, 2020 ([The Morning](https://www.themorning.lk/uber-card-payments-contentious-but-change-unlikely)). Early cash-out from LKR 100, 2022 (Sunday Times) | Says card money reaches drivers' accounts immediately, 2022 (Sunday Times) | A schedule set by the admin. Start: every Friday |
| Cash trips | The commission becomes a debt of the driver, who must pay it to keep driving ([Uber Kenya](https://www.uber.com/ke/en/drive/driver-app/service-fee-payment-method/)) | Not published. A 2024 [investor report](https://cdn.cse.lk/cmt/upload_report_file/3218_1727936625518.pdf) mentions stricter collection from drivers | The debt is taken from the next payout |
| Bank details | Must match the bank statement exactly ([Uber India](https://www.uber.com/in/en/drive/basics/how-payments-work)) | Not published | Checked by an admin before the first payout |

Neither company publishes its full settlement rules for Sri Lanka. Several figures are from press reports of 2020 to 2022 and may have changed.

**The important difference:** a taxi ride is paid when it ends. Our customers pay days before they travel. So the money is not the owner's until the trip is finished, and refunds before departure never touch a payout.

## 2. Company, vans and drivers

- One company account, also for a person with one van. It holds any number of vans and one checked bank account. All earnings go there.
- Each van has its own documents, main driver and timetable. Vans of one company can travel at the same time, each with its own driver.
- Each driver has an own login and belongs to one company. Drivers see their trips, passengers and tickets, not the company's money. Backup drivers are possible.
- An owner who drives uses one login for both.
- Drivers have no bank account and no payouts here. What a company pays its drivers is its own matter.

| No. | Rule |
|---|---|
| V1 | Two vans of one company can run at the same time with two drivers. One van or one driver is never on two overlapping trips |
| V2 | A driver needs an own login, a verified licence and an active account before getting a trip |
| V3 | A van has one main driver at a time, and a driver is the main driver of one van. A driver can be the backup for others |

## 3. The way of the money

```mermaid
sequenceDiagram
  participant C as Customer
  participant G as Payment gateway
  participant P as Platform
  participant B as Platform's bank
  participant O as Owner's bank
  C->>G: pays LKR 4,800
  G->>P: signed message: paid
  P->>C: booking confirmed, ticket
  G->>B: pays out, minus the gateway fee
  P->>P: matches the deposit with its payments
  Note over P: the trip is finished
  P->>P: payout day: statement for the owner
  P->>B: transfer LKR 4,320
  B->>O: bank transfer
  B->>P: paid or returned
```

| | LKR |
|---|---|
| Customer pays | 4,800 |
| Commission, 10% | 480 |
| Owner receives | 4,320 |

**The gateway fee comes out of the commission**, because the owner receives the full LKR 4,320. At PayHere's published 2.69% to 3.30% it is LKR 129 to 158 for this booking. About LKR 320 to 350 of the 480 remains before monthly fees, transfer fees and tax.

## 4. Rules

| No. | Rule |
|---|---|
| P1 | An amount can be paid out only when the trip is finished |
| P2 | Each statement shows customer payments, commission, amounts moved with customers, cash already collected, earlier balance and the amount to receive |
| P3 | An online payment is paid out only after the gateway has sent the money to the platform's bank |
| P4 | No payout without a verified bank account. Until then the earnings wait. Owners cannot verify their own account |
| P5 | Money goes only to the owner's own verified account, for exactly the amount of the statement. New bank details are checked again |
| P6 | A statement is paid once, also when two payout runs start together |
| P7 | A statement is "paid" only when the bank confirms. A returned transfer stays on record and is sent again |
| P8 | Closed statements and the division of a price never change. Corrections are new lines |
| P9 | If a refund comes after the payout, the owner's share is taken from the next payouts |
| P10 | After a late cancellation the commission applies to what the customer did not get back. With 50% of LKR 4,800: platform 240, owner 2,160 |
| P11 | After a transfer the receiving company is paid its own seat price, at most what is left after the one commission. The first company gets nothing from the trip. The [difference](../SRS/seat-reservation-and-full-van-hire.md) goes to the platform, unless the admin sets another policy |
| P12 | Cash is off until the admin allows it, for everyone or for one company. The commission is the same as online. The company owes it, and it is taken from the next payouts |
| P13 | A seat booking stores which version of the transfer notice the customer accepted |
| P14 | Every payout setting must be filled in. Nothing falls back to a number in the code |
| P15 | Every movement is written twice in the ledger, and each transaction adds up to zero |
| P16 | An admin can send money back after a complaint, once the trip is over. When the company pays, the whole amount is taken off its next payouts, and the commission stays as it was |
| P17 | When the platform pays, the company keeps its earnings |
| P18 | Together with earlier refunds never more goes back than the passenger paid for the seats or the van. Extra charges are not part of it |
| P19 | What a passenger paid the driver in cash cannot be sent back from the admin page. The company gives it back |
| P20 | A payment that is not in the bank after 7 days (`DEPOSIT_LATE_DAYS`) is shown to the admin as late. Comparing single payments with a statement of the payment company comes with the real gateway |
| P21 | The money of a trip is shown together with the trips that its passengers were moved to or came from. What a passenger paid or got back counts at the company that sold the booking |
| P22 | A company can take back a wrong cash record with a reason, until the cash is in a payout statement. The record stays readable, the passenger gets a message, and the right amount is recorded again |
| P23 | A booking that takes the place of an earlier one is paid with the value of that one. Later refunds go back to the payments behind it, the newest first, and never add up to more than was paid |
| P24 | Nobody earns anything from a held ticket. When it is used, the commission and the earnings belong to the new booking. When an admin pays it out with less than its value, the kept part is divided like after a late cancellation |

A Thursday trip that was paid for on Wednesday can miss the Friday payout, because its money may still be with the gateway. It is then paid the following Friday. The owner sees the expected date.

### States

| Record | States |
|---|---|
| Bank account | PENDING, VERIFIED, REJECTED, REPLACED |
| Refund | REQUESTED (an admin decides, only for a wrong amount), APPROVED (at once when the terms decide), SENT, SUCCEEDED, FAILED (an admin sends it again), REJECTED |
| Payout statement | DRAFT, APPROVED, PAID, CARRIED (moves to the next one), CANCELLED |
| Bank transfer | CREATED, SENT, PAID, RETURNED |

### Checking a bank account

The owner enters bank, branch, account number and name, and uploads a photo of the bank book or statement. An admin compares the name with the identity card. A small test transfer or a name check by the bank can be used where available. I found no public confirmation that Sri Lankan bank transfers check the name of the receiver, so the check must happen before the first payout.

## 5. Settings in the admin dashboard

| Setting | Start value |
|---|---|
| Commission | 10% |
| Refund after cancelling, in steps | 72 hours or more before departure 100%, 48 hours 80%, 12 hours 70%, later 50% |
| Payout rhythm: daily, weekly, every two weeks, monthly | Weekly, Friday |
| Smallest payout | LKR 0 |
| Waiting time after the trip | 0 hours |
| Payouts sent automatically, or after an admin approves | Automatically |
| Cash payment | Off |
| Difference after a move: platform, first company, shared, or decided each time | Platform |

Each setting can apply to everyone, one owner or one product, has a start date and keeps its history.

## 6. Gateway and bank

Published fees, checked on 30 December 2026. Contracts may differ.

| Gateway | Fee per payment | Monthly fee | Limits | Money arrives |
|---|---|---|---|---|
| [PayHere Lite](https://support.payhere.lk/limits-and-fees) | 3.30% | None | LKR 50,000 per payment, 200,000 a month | [After 2 days](https://support.payhere.lk/general-questions) |
| PayHere Plus | 2.99% | LKR 3,990 | LKR 250,000 per payment, 3 million a month | After 2 days |
| PayHere Premium | 2.69% | LKR 9,990 | LKR 1 million per payment, no monthly limit | After 2 days |
| [WEBXPAY](https://infinitude.lk/blog/online-payments/best-payment-gateways-in-sri-lanka-2025-complete-guide-with-latest-pricing-fees/) (2025 comparison, not its own page) | 2.5% to 2.8% | LKR 2,490 to 8,990 on two plans | Not found | After 1 day |

**Recommendation: start with PayHere Plus.** Its documents are public, it has a [refund interface with partial refunds](https://support.payhere.lk/api-&-mobile-sdk/refund-api), and any business entity in Sri Lanka can apply. Lite cannot take a full van at LKR 65,000. Premium becomes cheaper than Plus from LKR 2 million a month. Ask PayHere first:

1. Does Plus include the refund interface? Its page asks for a permission named "Automated Charging API", and automated charging is a Premium feature.
2. Does it accept a marketplace that passes money on to van owners?
3. What does it charge when a customer is refunded? The customer [gets the full amount back](https://support.payhere.lk/refund-process), and a refund after the money was paid out waits until there is enough balance.

**I found no Sri Lankan gateway that states it can split a payment between platform and owner.** So the platform collects the money and pays owners from its own bank account:

| Step | How | When |
|---|---|---|
| Launch | The system prepares one file with all payouts, and an admin uploads it to the bank's business portal | From the first payout |
| Later | The system sends the transfers through the bank's own interface | When the bank has approved it |

Commercial Bank and DFCC describe such interfaces, and Sampath has a developer portal ([comparison](https://advice.lk/best-business-banking-sri-lanka/)). A transfer through [CEFTS](https://ft.lk/business/CBSL-sets-maximum-limits-on-transaction-values-and-fees-of-CEFTs/34-773562) works in real time, up to LKR 5 million, and costs at most LKR 25 online. Until the bank interface is connected, payouts are therefore automatic up to the upload.

Gateway and bank are adapters in the code, so either can be changed. Development uses sandbox adapters.

## 7. Check before real money

- **Central Bank:** may the platform hold customers' money until the trip and then pay owners? Card payments through service providers fall under a Central Bank direction of 2018 whose text I could not read. Ask the bank, the gateway and a lawyer.
- **VAT:** a 2026 Bill lowers the [registration threshold](https://www.ft.lk/business/Govt-widens-VAT-net-new-Bill-cuts-threshold-taxes-digital-services-raises-financial-sector-levy/34-791395) to LKR 36 million a year. An accountant should say what counts and how commission invoices must look.
- **Bank account:** keep customers' money in a separate account from the company's own money.

## 8. Where it is built

| Part | Phase |
|---|---|
| Settings with dates | 3 |
| Company account with bank account check, driver accounts | 4 |
| Vans registered under the company | 5 |
| Main and backup driver, timetable of each van | 6 |
| Transfer notice in the booking steps | 8 |
| Payments, refunds, statements, payouts, admin money screens | 12 |
| Payout messages | 14 |
| Live gateway and bank | 18 |
