# Software requirements

First version, Phase 1. Each phase extends its own part. The project owner's master brief is the source; this document gives the rules numbers so that tests and pull requests can refer to them.

## Purpose

A marketplace that connects passengers in Sri Lanka with vehicle owners and drivers. It sells three products, in two sections of the apps: Seat Reservation (the first two) and Full Van Hire:

| Product | What is sold | Phase |
|---|---|---|
| Return trip | Seats or the whole van on a journey that would otherwise be empty | 8 |
| Daily van | Seats on a recurring service | 9 |
| Private hire | A whole vehicle, after a quote | 10 |

First areas: Jaffna, Colombo and Bandaranaike International Airport.

## Users

| User | App | Does |
|---|---|---|
| Passenger | Android, web | Searches, books, pays, travels, reviews |
| Owner | Web, Android | Runs the company account: registers vans, drivers and a bank account, sells trips, receives payouts. May also drive with the same login |
| Driver | Android | Own login: drives assigned trips, checks tickets, collects cash where allowed, shares location during trips |
| Support, finance, admin | Web | Verifies, resolves, refunds, settles, configures |

## Rules that must always hold

| No. | Rule | Phase |
|---|---|---|
| R1 | Seats sold never exceed the verified passenger capacity, which excludes the driver | 5, 8 |
| R2 | A driver is never on two overlapping trips | 6, 8 |
| R3 | A vehicle is never on two overlapping trips | 6, 8 |
| R4 | Only a verified driver with a valid licence is assigned | 4, 8 |
| R5 | A suspended driver gets no new assignment | 4, 8 |
| R6 | A seat has one holder | 11 |
| R7 | A trip is sold by seat or as a whole van, never both. The first confirmed booking decides, and cancelling does not undo it | 8, 11 |
| R8 | A repeated payment message has no further effect | 12 |
| R9 | An expired booking never takes a seat silently | 11 |
| R10 | Cash due is not shown as cash collected | 12 |
| R11 | An owner never sees or changes another owner's data | 3 onwards |
| R12 | Every driver change is audited, and affected people are told | 6, 14 |
| R13 | An extra charge is payable only after the passenger approves it | 10 |
| R14 | A ticket boards once | 11 |
| R15 | Location is shared only during an active trip | 14 |
| R16 | An unverified vehicle cannot be sold | 5, 8 |
| R17 | A backup can be restored | 16 |

R1 to R17 match the 17 mandatory scenarios of the brief. The rules for the two booking sections (H1 to H4), transfers (T1 to T8), their money trail (M1 to M4, D1 to D9), refusing a transfer (F1 to F6) and business rules (B1 to B3) are in [Seat reservation, full van hire and business rules](seat-reservation-and-full-van-hire.md). The rules for vans and drivers (V1 to V3) and money (P1 to P15) are in [Payments and payouts](../payments/payments-and-payouts.md).

## Quality

| Topic | Requirement |
|---|---|
| Languages | English, Tamil and Sinhala everywhere a customer reads |
| Money and time | LKR, Asia/Colombo |
| Brand | Name, logo and domain are configuration |
| First load target | 100 active users, 50 simultaneous attempts on one trip, 500 vehicles, 1,000 trips a day, 100 GPS sessions |
| Accessibility | WCAG 2.2 AA contrast, keyboard use, labels for screen readers |
| Privacy | Documents private, logs masked, location deleted after a set period |

## Built so far

Public settings, health checks, error format, audit store, and five app shells with language choice and connection status.
