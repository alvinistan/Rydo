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
| T1 | The receiving company earns its own seat price, at most what is left after the one commission. The first company earns nothing from the trip |
| T2 | The booking reference, the confirmed price, the payments and the original trip never change |
| T3 | A booking moves as a whole. Its seats are never split over two vans |
| T4 | If the receiving company is dearer, the customer still never pays extra |
| T5 | A booking moves only through a recorded transfer |
| T6 | Both trips have the same route and the same date |
| T7 | A company or an admin can move passengers until 6 hours before departure, counted from the earlier of the two trips. Passengers answer until 3 hours before, and no answer counts as yes. An admin can change both times, but passengers always keep time to answer |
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
| F3 | On another trip the customer still pays the original price. The new company earns as in T1 |
| F4 | The answer is possible until the set number of hours before departure |
| F5 | The policy that was in force at the move applies, even if an admin changes it later |
| F6 | The policy says what silence means: travelling on the new trip, or a refund |

### The money

The platform takes its commission once, when the booking is made. The receiving company earns its own seat price, but never more than what is left after that commission. Anything still left is **the difference**.

| | Jana's price 4,000 | Jana's price 4,400 or 5,000 |
|---|---|---|
| Customer paid at Nila Travels | LKR 4,800 | LKR 4,800 |
| Platform commission, 10%, once | LKR 480 | LKR 480 |
| Left | LKR 4,320 | LKR 4,320 |
| Jana Travels receives | LKR 4,000 | LKR 4,320 |
| Difference, by default to the platform | LKR 320 | LKR 0 |
| **Platform in total** | **LKR 800** | **LKR 480** |
| Nila Travels receives | LKR 0 | LKR 0 |

The project owner confirmed both columns on 30 December 2026. The customer never pays extra, and the platform never pays out more than it received.

**Who gets the difference** is a policy in the admin dashboard:

| Choice | Effect on LKR 320 |
|---|---|
| **Platform keeps it (default)** | Platform 320 |
| First company gets it | Nila 320 |
| Shared, with percentages | For example 160 each |
| Admin decides each time | Held until an admin decides and gives a reason. Jana is paid all the same |

The money trail of a booking has one line for each step, and lines are never edited:

| Line | For | Customer paid | Commission | Company earns | Held |
|---|---|---|---|---|---|
| BOOKING | Nila | 4,800 | 480 | 4,320 | |
| TRANSFER_OUT | Nila | | | -4,320 | |
| TRANSFER_IN | Jana | | | 4,000 | |
| DIFFERENCE | held until the trip is finished | | | | 320 |

When the difference is given out, a second DIFFERENCE line takes it out of "held", and a DIFFERENCE_SHARE line shows each receiver and the policy. A refund adds a REFUND line. The move itself is stored with who decided it, when and why.

| No. | Rule |
|---|---|
| M1 | The trail shows the booking, the commission, the move, the adjustment of the first company and the receiving company |
| M2 | A booking has one commission line. The database refuses a second one |
| M3 | This also holds when a customer is moved more than once: only the last company earns |
| M4 | With cash, Jana collects LKR 4,800, earns 4,000 and owes the platform 800: the commission of 480 and the difference of 320 |
| D1 | The difference is a line of its own and is never added to the receiving company |
| D2 | Until it is given out it is held, also when a policy has been ended without a new one. This does not delay the payout of the receiving company |
| D3 | It is given out once, and the trail shows to whom and under which policy |
| D4 | The policy in force at the move applies. If there was none, the policy in force when it is given out applies |
| D5 | It is given out only after the trip is finished |
| D6 | A refund reduces commission, earnings and difference in the same proportion. Shares already given out are taken back first |
| D7 | When an admin decides each time, the decision is stored with name and reason and cannot be edited |
| D8 | A move between two vans of the same company leaves no difference |
| D9 | At the end of every transaction the lines must add up to the booking, or the database refuses it |

A company whose price after commission is higher than what is left earns less than with its own sale. It can close its trips to transfers.

## Passengers move their seats or hold the ticket

Decided on 2 January 2027. This is the passenger's own choice and has nothing to do with the moves above, which a company or an admin makes.

| No. | Rule |
|---|---|
| G1 | A passenger can move the seats of a booking paid online to another trip on the same route, on any date, if that trip has enough free seats |
| G2 | A passenger can hold the ticket instead. The seats go back on sale and the passenger gets a token. It is valid for 6 months, works once, and only with the same account |
| G3 | Both are possible until 3 hours before departure. An admin can change the times and the months, or switch each of them off |
| G4 | If the new trip costs more, the passenger pays the rest first. Until then the old seats stay. If it costs less, the rest goes back |
| G5 | The new trip is a new booking with its own number, its own tickets and today's rules. The first company earns nothing from the old one, the new company earns as with any booking |
| G6 | *Choice of the developer:* cancelling the new booking never gives back a higher percentage than cancelling the old one at the moment of the change. Otherwise everybody would move first and cancel then |
| G7 | *Choice of the developer:* only seats paid online. Cash bookings and full vans can be cancelled and booked again |
| G8 | An admin can do the same for a passenger, with a reason. If money is missing, the passenger has 3 hours to pay. An admin can also pay a token out |
| G9 | The money of a token that nobody used in time stays recorded, and an admin decides each time what to pay back (decided by the owner of the platform on 2 January 2027) |

## Booking Management for admins

Decided on 2 January 2027. It covers van bookings and shared cars.

| No. | Rule |
|---|---|
| J1 | An admin finds a passenger by the whole mobile number or the whole NIC number. There is no list of passengers and no search by a part of a number |
| J2 | *Choice of the developer:* a passenger can give the NIC number in the account, and can remove it. It is stored encrypted. Everybody, admins too, sees only the last four characters |
| J3 | The admin sees all bookings of the passenger, and for each one the payments, the refunds with their state, the ticket hold with its token and what admins did |
| J4 | An admin can hold a ticket, move the seats, use or pay out a token, and cancel. Each needs a reason and a confirmation. Shared cars can only be cancelled |
| J5 | When cancelling, the refund follows the terms of the booking, or is the whole price, or another amount that is not more than the passenger paid |
| J6 | Moving and holding end for an admin at the same time as for the passenger, 3 hours before departure at the start |
| J7 | Every search, every booking that is opened and every change is in the audit log with the admin, the time and the reason. A number that was typed is never written there |

## 3. Business rules in the admin dashboard

| Rule | Default | Key |
|---|---|---|
| Platform commission | 10% | `COMMISSION` |
| Refund after cancelling, in steps | 72 hours or more before departure 100%, 48 hours 80%, 12 hours 70%, later 50%. Decided on 2 January 2027. Older bookings keep their rule | `CANCELLATION` |
| Owner payouts | Every Friday | `PAYOUT` |
| Transfer deadline | 6 hours before departure. Decided on 2 January 2027 | `TRANSFER_DEADLINE` |
| Cash payment | Off | `CASH_PAYMENT` |
| Extra charges of a hired van | Off. *Suggested limits:* waiting and extra stop LKR 1,500, toll and parking LKR 2,000. Only kinds with a limit can be asked for | `EXTRA_CHARGES` |
| Moving own seats, holding a ticket | Both allowed until 3 hours before departure, a token is valid for 6 months. Decided on 2 January 2027 | `PASSENGER_CHANGES` |
| Difference after a move | The platform receives it | `TRANSFER_DIFFERENCE` |
| Refusing a transfer | Allowed. Answer until 3 hours before departure, silence means travelling in the new van (decided on 2 January 2027). *Suggested:* 100% back, another trip is offered | `TRANSFER_REFUSAL` |

A rule can apply to everyone, to one company or to one product. The most specific one wins.

| No. | Rule |
|---|---|
| B1 | Every change has a start date, never in the past, and is kept with the name of the admin. Old rules cannot be edited or deleted |
| B2 | A booking keeps the commission and cancellation rules it was made under. |
| B3 | A planned change starts by itself on its date |
| B4 | A rule can be for one company only. It wins over every general rule, also over one for a service. When it ends, the general rule applies again. Extra charges and the changes by passengers are the same for all companies |
| B5 | With every change, each company keeps time between the last moment to move passengers and the last moment to answer. A general change that would break this for a company with its own rule is refused |

## Boarding

These rules fill gaps in the requirements. They were chosen while building and are not yet confirmed by the project owner.

| Rule | |
|---|---|
| K1 | A ticket is checked while its trip is on the road: with the camera, by its number, or by a tap in the boarding list |
| K2 | A ticket boards once. Every check is kept, also of a ticket that is used, cancelled, for another trip or unknown |
| K3 | A boarding by mistake can be taken back until the trip ends |
| K4 | "Did not come" is always said by a person and never set by itself. Nobody of the booking may be on board, and no cash may have been taken. During the trip it ends when a ticket of the booking boards |
| K5 | The passenger gets a message, so that a wrong record is noticed |
| K6 | A passenger who paid online and does not come gets nothing back, and the company earns the seat |
| K7 | A passenger who wanted to pay the driver and does not come pays nothing. The company earns nothing and owes no commission. The company can still record this after the trip |

## Who sees the passengers

Q1 to Q5 are the rule of the project owner of 1 January 2027 for all three services. Q6 to Q11 fill gaps, were chosen while building and are not yet confirmed.

| Rule | |
|---|---|
| Q1 | Before the release, the company and the driver see only how many people travel, how many of them are women and men, the seats and the state of the bookings. Booking numbers are hidden too. The server leaves out everything else, so it is in no answer, list or notification |
| Q2 | An admin releases one trip by hand, or it happens by itself some hours before the departure. The start value is 4 hours. An admin can change it from 1 to 168 hours, or switch it off |
| Q3 | After the release, the company and the driver of the trip see names, phone numbers, places, seats and booking numbers. Nobody else does |
| Q4 | A trip is released once. Who did it, how and when is kept and cannot be changed |
| Q5 | A booking that is paid after the release is visible at once. If the departure or the setting changes before the release, the time moves with it. A driver who no longer drives the trip sees nothing more |
| Q6 | Each passenger is asked "Woman or man?" when booking, and can answer "Prefer not to say". These are counted as "Not stated". For a full van the numbers are optional |
| Q7 | The details of a cancelled booking or trip are hidden again |
| Q8 | A trip that starts without a release shows the driver only seats and booking numbers, so that tickets can be checked |
| Q9 | A trip that ended without a release stays closed |
| Q10 | A release cannot be taken back |
| Q11 | Notifications to companies, drivers and car owners name no passenger, also after the release. News of a booking or of a message has no booking number |

## Live tracking

| Rule | |
|---|---|
| L1 | The phone of the driver sends its place only while the trip is on the road. The database refuses every other point, also points from before the start |
| L2 | A trip can also start without the location. The passengers then see that the trip is running, but not the van |
| L3 | Only passengers with a confirmed booking see the van, and only their own. The company, the admin and other passengers have no page for it. The one exception is an open emergency, see N5 |
| L4 | A passenger can make one link for family and friends. It shows the van, the route, the driver's name and the number plate, and nothing about the passenger. It ends with the trip or when the passenger stops it |
| L5 | The arrival time is the timetable plus how late the van is at the nearest point of its way. Nobody is told to come earlier than the timetable |
| L6 | Points are deleted after 30 days, a setting of the server |

### Notifications

| Rule | |
|---|---|
| M1 | A notification is kept in English, Tamil and Sinhala, so that it follows the language of the reader. It is written together with what it is about: if a booking fails, nobody is told about it |
| M2 | One person can have several roles. The passenger website and app show what concerns a passenger or a car owner, the company website what concerns the company, and the driver app what concerns the driver, and the company too for an owner who drives |
| M3 | Things that cannot wait also go out as a text message: bookings, moves, cancellations, a new driver, refunds and trips given or taken away. The rest is only in the apps |
| M4 | A passenger is reminded on the day before the trip, between 8:00 and 20:00, unless the booking was made within the last six hours |
| M5 | A company and its drivers are told 30 and 7 days before a paper ends |
| M6 | Notifications are deleted after 180 days, a setting of the server. Opening the page marks them as seen |

### Help and emergencies

| Rule | |
|---|---|
| N1 | The emergency button first shows the numbers of the police (119) and the ambulance (1990), so that nobody calls by accident. Calling also alerts the team and never waits for it. The numbers are there without logging in |
| N2 | A person has one open emergency at a time. Pressing the button again brings the same one back to the top |
| N3 | A driver reports a problem on a trip with one tap. The company gets a notification and a text message, and the team sees it |
| N4 | What a passenger writes is read by the team only, because it may be about the company |
| N5 | The team sees the last place of the van only while an emergency on that trip is open. Every look is written to the audit log |
| N6 | Every message is kept as it was written. Closing needs a note about what was done, which only the team sees |
| N7 | About a booking, the team can write to the passenger and the company together. Only then the company knows of the complaint. It sees what the team wrote and its own answers, never the words of the passenger, and the passenger does not see what the company answered |
| N8 | An admin decides a complaint: how much goes back, and whether the company or the platform pays. Both sides get a notification, and the decision is in the audit log. How the money is divided is in the [payment rules](../payments/payments-and-payouts.md), P16 to P19 |
| N9 | An emergency rings on every open page of the admin website until somebody of the team takes it. Everybody then sees who that is. Answering the person also takes it. If the person presses the button again, it rings again |
| N10 | The phones that the team has listed get a text message at once, and after 5 and 10 minutes while nobody has taken the emergency. It names only the number of the conversation, never the person. It needs the SMS company |
| N11 | A company chooses what it is told about: bookings, trips with few bookings, requests for a full van, papers that end, and new reviews. New reviews are off at the start, the others are on. Login codes and messages about money, emergencies, moved passengers, checks and the bank account are always sent |
| N12 | Between 24 and 8 hours before departure, a company is told once when less than a third of the seats of a trip are sold |
| N13 | A company reads the reviews about it with the short name of the passenger, the trip, the van and the driver, never with the number of the booking. Hidden reviews count nowhere |
| N14 | A company changes its contact number and town itself, also after the check. Only the team can change the name, because it was checked with the papers |

The transfer deadline and the refusal policy are the rules in force at the moment of the transfer. The payout rule is the one in force when the payout is prepared.

## Ratings

These rules are the choice of Claude. Kani has not confirmed them.

| Rule | |
|---|---|
| R1 | A passenger can rate a finished van trip once, within 30 days: 1 to 5 stars, what was good, and a text if they like. It can't be changed afterwards |
| R2 | The rating belongs to the company that made the trip. For a moved passenger that is the new company |
| R3 | Everybody can read the ratings of a company with a trip on sale. The passenger is shown with the first name and one letter, or as "A passenger" if the account has no name |
| R4 | A company without a rating is shown as "new owner" |
| R5 | An admin can hide a rating with a reason, and show it again. Its text never changes. A hidden one does not count. Both are in the audit log |

## Seat layouts and seats for sale

Requirements from the project owner, 1 January 2027. The front seat beside the driver can be booked in every layout. The driver's seat is never a passenger seat.

| Layout | Passenger seats | On sale |
|---|---|---|
| Standard van | 10 | 10: the front seat and three rows of three |
| Bus-style van | 10 | 7: the last row of three is unavailable |
| No seats | 1 | Only the front seat is drawn. The van is sold as a full van only |
| Own layout | As on the registration | The company places each seat and says which are available |

| No. | Rule |
|---|---|
| S1 | A van has one current layout. A change makes a new version, and trips on sale keep the layout they were sold with |
| S2 | For each trip the company can make seats unavailable or available, before and after publishing. The layout of the van stays the same |
| S3 | A booked seat, or one that somebody is paying for, cannot be made unavailable. At least one seat stays available |
| S4 | An unavailable seat cannot be held or booked. The server refuses it, and so does the database itself |
| S5 | The number of seats that passengers see is the number of available seats. Empty and unavailable seats cost no commission: it is counted only on paid, confirmed bookings |
| S6 | Every change of the seats of a trip is kept with its time and person. An admin sees the layouts of a van, the seats of a trip and all changes, but cannot change the seats, so no booking loses its seat |
| S7 | Trips of a daily service follow the layout of the van until the company chooses other seats for one of them |

A van with another number of seats gets the same pattern: rows of three, and the seats that do not fill a row sit beside the driver. This pattern, the "No seats" reading of the drawing, and S6 for admins are choices of the developer.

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
| Who keeps the money of a token that was not used within 6 months? | It stays recorded, and an admin can pay it out |

## 6. Assumptions

- The receiving company does not approve each transfer. It can close a trip to transfers beforehand.
- When a late cancellation keeps 50%, commission is taken from the kept part and the rest goes to the company that would have driven.
- Ladies-designated seats are respected when new seats are given. If that is impossible, the transfer is not offered.
- The owner of the first trip does not see the receiving company's price. Only the admin does.
