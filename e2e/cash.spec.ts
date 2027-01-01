import { type Browser, expect } from "@playwright/test";
import { test } from "./accessible";
import { loginAsAdmin, loginWithSms, query, release } from "./people";
import { ADMIN, expectToFitAPhone } from "./registration";
import { day, shot, tripOnSale } from "./trip-on-sale";

const PASSENGER = "http://localhost:5173";
const OWNER = "http://localhost:5174";

const visitor = async (browser: Browser) => (await browser.newContext()).newPage();

test("a passenger pays the driver, and the commission comes from the next payout", async ({ browser }) => {
  test.setTimeout(120_000);
  const owner = await visitor(browser);
  const trip = tripOnSale(await loginWithSms(owner, OWNER), day(200 + (Math.floor(Date.now() / 1000) % 20)));
  const company = query(`SELECT owner_id FROM trips WHERE id = '${trip.id}'`);

  // Cash is off until an admin allows it
  const passenger = await visitor(browser);
  await passenger.goto(`${PASSENGER}/my-trips`);
  await expect(passenger.getByRole("heading", { name: "What is your mobile number?" })).toBeVisible();
  await loginWithSms(passenger);
  await passenger.goto(`${PASSENGER}/trips/${trip.id}/book?seats=3`);
  await passenger.getByLabel("Full name").fill("Paying Person");
  await passenger.getByRole("radio", { name: "Man", exact: true }).check();
  await passenger.getByRole("button", { name: "Continue to payment" }).click();
  await expect(passenger.getByRole("button", { name: "Tick the box above to pay" })).toBeVisible();
  await expect(passenger.getByText("Cash to the driver")).toBeHidden();
  query(`INSERT INTO business_rules (rule_key, owner_id, value, effective, reason) VALUES ('CASH_PAYMENT', '${company}', '{"enabled": true}', tstzrange(now(), NULL), 'End-to-end test')`);
  await passenger.reload();
  await passenger.getByRole("radio", { name: "Cash to the driver" }).check();
  await expect(passenger.getByText("Pay LKR 4,800 when you board")).toBeVisible();
  await expect(passenger.getByRole("button", { name: "Tick the box above to book" })).toBeDisabled();
  await passenger.getByRole("checkbox", { name: "I understand that my van may change" }).check();
  await shot(passenger, "cash-pay");
  await expectToFitAPhone(passenger, PASSENGER, [new URL(passenger.url()).pathname]);
  await passenger.getByRole("radio", { name: "Cash to the driver" }).check();
  await passenger.getByRole("checkbox", { name: "I understand that my van may change" }).check();
  await passenger.getByRole("button", { name: "Book my seats" }).click();
  await expect(passenger.getByRole("heading", { name: "Bring LKR 4,800 in cash" })).toBeVisible();
  await shot(passenger, "cash-booked");
  const mine = new URL(passenger.url()).pathname;
  await passenger.getByRole("link", { name: "Cancel this booking" }).click();
  await expect(passenger.getByText("You pay nothing", { exact: false })).toBeVisible();
  await expectToFitAPhone(passenger, PASSENGER, [mine, `${mine}/cancel`]);
  await passenger.goto(PASSENGER + mine);

  const booking = query(`SELECT reference FROM bookings WHERE trip_id = '${trip.id}'`);

  // Somebody else books with cash and will not come
  const absent = await visitor(browser);
  await absent.goto(`${PASSENGER}/my-trips`);
  await expect(absent.getByRole("heading", { name: "What is your mobile number?" })).toBeVisible();
  await loginWithSms(absent);
  await absent.goto(`${PASSENGER}/trips/${trip.id}/book?seats=5`);
  await absent.getByLabel("Full name").fill("Absent Person");
  await absent.getByRole("radio", { name: "Man", exact: true }).check();
  await absent.getByRole("button", { name: "Continue to payment" }).click();
  await absent.getByRole("radio", { name: "Cash to the driver" }).check();
  await absent.getByRole("checkbox", { name: "I understand that my van may change" }).check();
  await absent.getByRole("button", { name: "Book my seats" }).click();
  await expect(absent.getByRole("heading", { name: "Bring LKR 4,800 in cash" })).toBeVisible();

  // The company records what its driver could not
  release(trip.id);
  await owner.goto(`${OWNER}/trips/${trip.id}`);
  await expect(owner.getByText("Pays cash", { exact: true })).toHaveCount(2);
  await expect(owner.getByText("You can record cash when the trip has started.")).toBeVisible();
  query(`UPDATE trips SET departs_at = now(), arrives_at = now() + interval '8 hours', occupied = tstzrange(now(), now() + interval '9 hours') WHERE id = '${trip.id}'`);
  await owner.reload();
  await owner.getByRole("button", { name: "Start this trip" }).click();
  query(`UPDATE tickets SET status = 'BOARDED', boarded_at = now() WHERE booking_id = (SELECT id FROM bookings WHERE reference = '${booking}')`);
  await owner.reload();
  await expect(owner.getByRole("row", { name: /Paying Person/ }).first()).toContainText("On board");
  await owner.getByLabel("Passenger", { exact: true }).selectOption({ label: await owner.getByRole("option", { name: /Absent Person/ }).innerText() });
  await owner.getByRole("button", { name: "Did not come" }).click();
  await expect(owner.getByText("The passenger gets a message.", { exact: false })).toBeVisible();
  await shot(owner, "cash-missed");
  await owner.getByRole("button", { name: "Yes, this passenger did not come" }).click();
  await expect(owner.getByRole("row", { name: /Absent Person/ })).toHaveCount(1);
  await expect(owner.getByRole("row", { name: /Absent Person/ })).toContainText("Did not come");
  await absent.goto(`${PASSENGER}/my-trips`);
  await expect(absent.getByText("Did not travel")).toBeVisible();
  const received = owner.getByLabel("Amount you received, LKR");
  await received.fill("5000");
  await owner.getByRole("button", { name: "Record cash" }).click();
  await expect(owner.getByText("That is more than this passenger still has to pay.")).toBeVisible();
  await received.fill("3,000");
  await owner.getByRole("button", { name: "Record cash" }).click();
  const row = owner.getByRole("row", { name: new RegExp(booking) }).filter({ hasText: "RC-" });
  await expect(row).toContainText("LKR 1,800");
  await owner.getByRole("button", { name: "Finish this trip" }).click();
  await expect(owner.getByText("Finished", { exact: true }).first()).toBeVisible();
  await shot(owner, "cash-company");
  await owner.goto(`${OWNER}/earnings`);
  await expect(owner.getByRole("row", { name: /Colombo – Jaffna/ })).toContainText("Cash not recorded yet");
  await shot(owner, "cash-earnings");

  // An admin sees what is missing
  const admin = await visitor(browser);
  await loginAsAdmin(admin);
  await admin.goto(`${ADMIN}/payouts`);
  const missing = admin.getByRole("row", { name: new RegExp(booking) });
  await expect(missing).toContainText("LKR 1,800");
  await shot(admin, "cash-admin");
  await expectToFitAPhone(admin, ADMIN, ["/payouts"]);

  // The company takes back a wrong record and then records the right amount
  await owner.goto(`${OWNER}/trips/${trip.id}`);
  await received.fill("1300");
  await owner.getByRole("button", { name: "Record cash" }).click();
  await expect(row).toContainText("LKR 500");
  await owner.getByRole("button", { name: /^Correct, RC-/ }).last().click();
  await owner.getByRole("button", { name: "Take back this record" }).click();
  await expect(owner.getByLabel(/^Why is RC-.* wrong\?$/)).toHaveAttribute("aria-invalid", "true");
  await owner.getByLabel(/^Why is RC-.* wrong\?$/).fill("I typed 1,300");
  await shot(owner, "cash-correct");
  await owner.getByRole("button", { name: "Take back this record" }).click();
  await expect(row).toContainText("Corrected: I typed 1,300");
  await expect(row).toContainText("LKR 1,800");
  await received.fill("1800");
  await owner.getByRole("button", { name: "Record cash" }).click();
  await expect(owner.getByRole("button", { name: "Record cash" })).toBeHidden();
  await expectToFitAPhone(owner, OWNER, [`/trips/${trip.id}`]);
  await admin.goto(`${ADMIN}/payouts`);
  await expect(admin.getByRole("heading", { name: "Payouts", exact: true })).toBeVisible();
  await expect(missing).toBeHidden();
  await passenger.reload();
  await expect(passenger.getByRole("heading", { name: "Paid to the driver" })).toBeVisible();
  await expect(passenger.getByText(/^Receipt RC-/)).toHaveCount(2);

  // The company has all the money, so it owes the commission
  await owner.goto(`${OWNER}/earnings`);
  const earning = owner.getByRole("row", { name: /Colombo – Jaffna/ });
  await expect(earning).toContainText(/-\s?LKR 4,800|-LKR 4,800|LKR -4,800|−LKR 4,800/);
  await expect(earning).toContainText("Ready");
  await shot(owner, "cash-earnings-ready");
});
