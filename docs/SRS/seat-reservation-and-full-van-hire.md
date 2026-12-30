# Seat reservation, full van hire and business rules

Requirements from the project owner, 30 December 2026. They add to the master brief and win where the two differ. The later messages of the same day are included: no minimum number of seats, company accounts with several vans, and the right to refuse a move. Payments and payouts have [their own document](../payments/payments-and-payouts.md). The database part is designed and tested; the application code follows in the phases named below.

## 1. Two booking sections, one availability

The apps have two separate sections:

| Section | Sells | Products behind it |
|---|---|---|
| Seat Reservation | Seats on trips with a fixed route and time | Return trips and daily vans |
| Full Van Hire | A whole van for a private journey | Private hire, and return trips the owner also offers as a whole |

Both use the same calendar of each van and driver. The first confirmed booking wins:

| No. | Rule |
|---|---|
| H1 | An owner may quote a hire for a van that has a seat trip without customers. While the hire customer pays, the seat trip is paused and nobody can book it |
| H2 | If the payment fails, the seat trip goes back on sale |
| H3 | If the hire is confirmed, the seat trip is withdrawn |
| H4 | As soon as one seat is booked, or held by a paying customer, the van cannot be hired for that time |

The owner is warned about the seat trip when writing the quote.

## 2. Moving customers to another trip

For example, Nila Travels has 2 of 11 seats booked and Jana Travels has 9 of 11 on the same route and day. The 2 customers can be moved to Jana.

1. There is no minimum number of seats, and one booking is enough. The system lists trips with the fewest seats sold first, and for each the trips on the same route and day with enough free seats.
2. The owner of the trip or an admin chooses one and confirms. The system suggests and never moves anyone by itself.
3. In one step the old seats are freed, new seats are taken, the tickets are replaced and the money is divided again.
4. Customers get the new company, van, driver, time, pickup point and seat.
5. Customers accept this notice before they pay for a seat: "Your booking may be transferred to another suitable van operating on the same route and date if the original van does not receive sufficient bookings. You will be notified in advance and provided with updated vehicle and travel details."
6. When nobody is left, the first trip is cancelled and its van and driver are free, also for a hire.

| No. | Rule |
|---|---|
| T1 | The receiving company earns what is left of the customer's price after the one commission of the original booking. The first company earns nothing |
| T2 | The booking reference, the confirmed price, the payments and the original trip never change |
| T3 | A booking moves as a whole. Its seats are never split over two vans |
| T4 | The receiving company's own price does not matter: the customer never pays extra and the company earns the same amount |
| T5 | A booking moves only through a recorded transfer |
| T6 | Both trips have the same route and the same date |
| T7 | A transfer is possible until 3 hours before departure, counted from the earlier of the two trips |
| T8 | Transfers and new bookings at the same moment can never overbook a van |

### When the customer does not agree

The move takes effect at once, so the customer has a sure seat. The message offers three answers:

| Answer | What happens |
|---|---|
| Accept | Nothing more to do |
| Choose another trip | Any trip on the same route and day with enough free seats, at the price already paid |
| Refuse | The booking is cancelled and the money is paid back |

| No. | Rule |
|---|---|
| F1 | Only the customer can answer, once for each move |
| F2 | A refusal pays back the percentage in the policy. No company and no commission keeps any of the refunded part |
| F3 | On another trip the customer still pays the original price. The new company earns the rest, as in T1 |
| F4 | The answer is possible until the set number of hours before departure |
| F5 | The policy that was in force at the move applies, even if an admin changes it later |
| F6 | The policy says what silence means: travelling on the new trip, or a refund |

### The money

The platform takes its commission once, when the booking is made. A move takes no second commission. The rest goes to the receiving company, whatever its own seat price is.

| | LKR |
|---|---|
| Customer paid at Nila Travels | 4,800 |
| Platform, 10%, once | 480 |
| Jana Travels, after the move | 4,320 |
| Nila Travels, after the move | 0 |

This replaces the earlier rule that the platform also kept a price difference.

The money trail of a booking has one line for each step, and lines are never edited:

| Line | Company | Customer paid | Commission | Company earns |
|---|---|---|---|---|
| BOOKING | Nila | 4,800 | 480 | 4,320 |
| TRANSFER_OUT | Nila | | | -4,320 |
| TRANSFER_IN | Jana | | | 4,320 |

The move itself is stored with who decided it, when and why. A refund adds a REFUND line for the company that has the customer then.

| No. | Rule |
|---|---|
| M1 | The trail shows the booking, the commission, the move, the adjustment of the first company and the receiving company |
| M2 | A booking has one commission line. The database refuses a second one |
| M3 | This also holds when a customer is moved more than once: only the last company earns |
| M4 | With cash, the receiving company collects LKR 4,800 and owes the platform the one commission of LKR 480 |

Because the receiving company's own price does not count, a move can earn it more or less than its own sale. After commission, a company that charges LKR 4,400 normally earns 3,960, and one that charges LKR 5,000 earns 4,500. A company that does not want this can close its trips to transfers.


## 3. Business rules in the admin dashboard

| Rule | Default | Key |
|---|---|---|
| Platform commission | 10% | `COMMISSION` |
| Free cancellation, and refund after it | Until 24 hours before departure, then 50% | `CANCELLATION` |
| Owner payouts | Every Friday | `PAYOUT` |
| Transfer deadline | 3 hours before departure | `TRANSFER_DEADLINE` |
| Cash payment | Off | `CASH_PAYMENT` |
| Refusing a transfer | Allowed. *Suggested:* 100% back, another trip is offered, answer until 1 hour before departure, silence means travelling | `TRANSFER_REFUSAL` |

A rule can apply to everyone, to one company or to one product. The most specific one wins.

| No. | Rule |
|---|---|
| B1 | Every change has a start date, never in the past, and is kept with the name of the admin. Old rules cannot be edited or deleted |
| B2 | A booking keeps the commission and cancellation rules it was made under. |
| B3 | A planned change starts by itself on its date |

The transfer deadline and the refusal policy are the rules in force at the moment of the transfer. The payout rule is the one in force when the payout is prepared.

## 4. Where it is built

| Part | Phase |
|---|---|
| Business rules, with admin screen | 3, right after login and roles |
| Seat Reservation section, shared calendar | 8 and 9 |
| Full Van Hire section, pausing and withdrawing seat trips | 10 |
| Trips with few bookings, transfers, refusing a transfer | 11 |
| Dividing the money, payouts | 12 |
| Messages to moved customers. **Transfers are switched on only then** | 14 |

## 5. Open questions

| Question | Until answered |
|---|---|
| Are the suggested values for refusing a transfer right? | The suggested values apply. An admin can change them at any time |

## 6. Assumptions

- The receiving company does not approve each transfer. It can close a trip to transfers beforehand.
- When a late cancellation keeps 50%, commission is taken from the kept part and the rest goes to the company that would have driven.
- Ladies-designated seats are respected when new seats are given. If that is impossible, the transfer is not offered.
- The owner of the first trip does not see the receiving company's price. Only the admin does.
