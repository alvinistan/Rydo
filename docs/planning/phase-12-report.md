# Report: payments and finance

31 December 2026. In the 14 phases of the development analysis report this belongs to phase 9, Payments and finance. The rules are P1 to P15 and M1 to D9 in [payments and payouts](../payments/payments-and-payouts.md).

No payment company and no SMS company is connected. Everything here works with a test payment, which a production server refuses.

## Built

| Part | What it does | Pull request | Migration |
|---|---|---|---|
| Money records, cancelling, refunds | Commission, company earnings and price differences are written down for every booking and always add up. A passenger cancels, or a company cancels a trip, and the refund follows with its steps | [20](https://github.com/alvinistan/rydo/pull/20) | V20 |
| Finishing trips | The driver or the company starts and finishes a trip. Then the price difference is given out | [22](https://github.com/alvinistan/rydo/pull/22) | V22 |
| Payouts | An admin records the money that arrives. On the payout day each company gets a statement. An admin gives the list of transfers to the bank and records its answer | [23](https://github.com/alvinistan/rydo/pull/23) | V24 |
| Cash | Off until an admin allows it, for everyone or for one company. See below | [26](https://github.com/alvinistan/rydo/pull/26) | V25 |

## Cash

- **Passenger**, on the website and in the Android app: chooses "Cash to the driver", pays the same price, and gets the ticket at once. At most 3 open cash bookings for each person. Cancelling costs nothing, because nothing was paid
- **Driver app:** what is to collect, by passenger. The driver records what was received, also in parts, and never more than the fare. A request that is sent twice counts once
- **Company website:** what each passenger owes, who took the money and when. The company can record cash when its driver could not
- **A wrong record** (V46): the company takes it back on its website with a reason, until the cash is in a payout. The passenger gets a message, and the right amount is recorded again. New table `cash_corrections`, new API `/trips/{id}/cash/corrections`
- **Admin website:** cash of finished trips that nobody has recorded
- **Money:** cash that is due is not counted as collected. A trip joins a payout only when all its cash is recorded. The commission is the same as online. The company keeps the cash, so its payout shrinks by it. If the commission is more than its card money, the rest is taken from the next payouts

New tables: `cash_dues`, `cash_collections`. New API: `/bookings/{id}/cash`, `/driver/trips/{id}/cash`, `/trips/{id}/cash`, `/admin/cash`.

A cash passenger who did not come: see [ticket scanning](phase-13-report.md).

## Not built yet

- A real payment company, and the bank list in the layout of the real bank
- Extra charges are not in the earnings and payouts. It is not decided whether commission applies to them. They can be paid online only
- The screens of the Android apps for cash were tested with a stand-in for the server, not on a real phone
- Tamil and Sinhala texts need a check by a native speaker

## Tests

| Check | Result |
|---|---|
| Backend on PostgreSQL and Redis | 312 passed, 10 of them for cash |
| Browser tests with the real backend and database | 34 passed, 1 of them for the whole way of the cash |
| Website code | 84 passed |
| Database design rules | 141 passed for vans, 98 for Car Sharing |
| Android code | 48 passed, 2 of them for cash, analysis clean |
