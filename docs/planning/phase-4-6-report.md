# Report for phases 4 to 6: companies, vans and drivers

30 December 2026. In the 14 phases of the development analysis report this is most of phase 6 and part of phase 3.

## Built

- **Company:** registration as a person or a business, papers, sending them for checking, and corrections. One company account holds several vans
- **Bank account:** one approved account for each company. A new one replaces the old one only after its own check, and the company gets an SMS. The admin sees when another company uses the same account
- **Vans:** registration from the catalogue, papers with their end dates, six photos, a seat layout with ladies and closed seats. The admin records the seats that the registration shows; nobody can sell more than the confirmed number
- **Drivers:** invited by mobile number, each with their own login. Licence, photo and days off. An owner can drive as well. A number works for one company at a time
- **Who drives which van:** one main driver, backup drivers, start dates and the history of earlier drivers
- **Admin:** a dashboard of what waits, lists, and check pages with approve, ask for a correction, do not accept, suspend and end the suspension. Every opening and every decision is in the audit log. Admins cannot check their own company
- **Driver app:** joining the company, licence number, photos from the camera or the gallery, and the state of the check

Papers are encrypted, checked by their content and not by their name, and open only for their owner and for admins. The place where a photo was taken is removed.

## Tables and API

- V7: `owners`, `owner_documents`, `owner_verification_history`, `owner_bank_accounts`
- V8: `drivers`, `driver_documents`, `driver_verification_history`, `driver_unavailability`
- V9: `vehicles`, `vehicle_feature_values`, `vehicle_seat_layouts`, `vehicle_seats`, `vehicle_images`, `vehicle_documents`, `vehicle_driver_assignments`, `vehicle_verification_history`
- 52 operations: `/owner` 8, `/vehicles` 15, `/drivers` 6, `/driver` 5, `/admin/owners` 4, `/admin/bank-accounts` 4, `/admin/drivers` 4, `/admin/vehicles` 5, `/admin/dashboard` 1

## Tests, all run on this machine

| Check | Result |
|---|---|
| Backend on PostgreSQL 16 and Redis | 143 passed |
| Web components and texts | 47 passed |
| Browser tests with the real backend and database | 20 passed |
| Android code | 17 passed, analysis clean, the driver app builds |
| The driver app's code sending photos to the real backend, run once by hand | Passed |
| Database design rules | 132 passed |

One browser test follows a company from registration to approval: papers, bank account, van, driver, a correction, all four checks by an admin, and every company page at phone width in three languages.

GitHub's checks run on the pull request. The driver app has not been tried on a real phone.

## Differences from the plan and the approved screens

- The lists of companies, drivers and vans in the admin website are simple. The drawn pages "Companies and drivers" and "Vehicles" are not agreed yet.
- The owner registers on the website. The same steps in the Android app follow with the other owner screens there.
- The driver's profile shows papers and days off. Asking for a day off, the van and the trips follow with trips.
- Payout dates and earnings are not shown, because there are no trips and payments yet.

## Not done yet

- Schedules, and the rule that a van or a driver has only one trip at a time: with trips
- Business rules for one company, and a page to add more staff
- Public photos of vans for passengers: with search
- **An SMS company** is still needed before real people can log in or be invited. **A payment gateway** is not chosen
- Tamil and Sinhala texts are drafts by Claude and need a native speaker

## Next

Places and routes, then trips and Seat Reservation with test payments.
