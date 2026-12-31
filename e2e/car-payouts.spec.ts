import { expect } from "@playwright/test";
import { test } from "./accessible";
import { buy, publishTrip } from "./car-trip";
import { loginAsAdmin, loginWithSms, query } from "./people";
import { close } from "./ready-car";
import { ADMIN, expectToFitAPhone } from "./registration";
import { shot } from "./trip-on-sale";

const SITE = "http://localhost:5173";

test.afterEach(close);

test("a car owner is paid after the trip, apart from the vans", async ({ page: owner, browser }) => {
  test.setTimeout(120_000);
  const { ride, trip } = await publishTrip(owner);
  const id = query(`SELECT owner_id FROM cs_trips WHERE id = '${trip}'`);
  query(`INSERT INTO business_rules (rule_key, owner_id, product_type, value, effective, reason) VALUES ('PAYOUT', '${id}', 'CAR_SHARING',
    '{"frequency": "DAILY", "minimumAmount": 0, "hoursAfterTrip": 0, "automatic": true}', tstzrange(now(), NULL), 'End-to-end test')`);
  const guest = await (await browser.newContext()).newPage();
  await loginWithSms(guest, SITE);
  await buy(guest, trip);
  await guest.context().close();
  const booking = query(`SELECT reference FROM cs_bookings WHERE trip_id = '${trip}'`);
  await owner.goto(`${SITE}/share-your-car/earnings`);
  await expect(owner.getByText("Trip not finished", { exact: false })).toBeVisible();

  // The trip is driven
  query(`ALTER TABLE cs_trips DISABLE TRIGGER USER;
    UPDATE cs_trips SET departs_at = now() - interval '9 hours', arrives_at = now() - interval '1 hour' WHERE id = '${trip}';
    ALTER TABLE cs_trips ENABLE TRIGGER USER`);
  await owner.goto(SITE + ride);
  await owner.getByRole("button", { name: "Start this trip" }).click();
  await owner.getByRole("button", { name: "Yes" }).click();
  await owner.getByRole("button", { name: "Finish this trip" }).click();
  await owner.getByRole("button", { name: "Yes" }).click();
  await expect(owner.getByText("Trip finished")).toBeVisible();
  await owner.goto(`${SITE}/share-your-car/earnings`);
  await expect(owner.getByText("Card money on its way", { exact: false })).toBeVisible();
  await shot(owner, "car-owner-earnings");

  // The payment company sends the money
  const admin = await (await browser.newContext()).newPage();
  await loginAsAdmin(admin);
  await admin.goto(`${ADMIN}/deposits`);
  await admin.getByRole("checkbox", { name: booking }).check();
  await admin.getByLabel("Number on the bank statement").fill(`GW-${booking}`);
  await admin.getByLabel("Fee of the payment company, LKR").fill("100");
  await admin.getByLabel("Amount in your bank, LKR").fill("4,400");
  await admin.getByRole("button", { name: "Record it" }).click();
  await expect(admin.getByRole("row", { name: new RegExp(`GW-${booking}`) })).toBeVisible();
  query("DELETE FROM payout_runs WHERE run_on = (now() AT TIME ZONE 'Asia/Colombo')::date");
  await expect.poll(() => query(`SELECT count(*) FROM settlements WHERE owner_id = '${id}' AND service = 'CAR_SHARING'`), { timeout: 20_000 }).toBe("1");
  const statement = query(`SELECT id FROM settlements WHERE owner_id = '${id}'`);

  // It is in the list for car owners, and not in the one for companies
  await admin.goto(`${ADMIN}/payouts`);
  await expect(admin.getByRole("heading", { name: "Payouts", exact: true })).toBeVisible();
  await expect(admin.locator(`a[href="/payouts/${statement}"]`)).toHaveCount(0);
  await admin.getByRole("link", { name: "Payouts to car owners" }).click();
  await expect(admin.locator(`a[href="/payouts/${statement}"]`)).toBeVisible();
  await shot(admin, "admin-car-payouts");

  // Somebody reported the owner, so an admin holds the money for a while
  await admin.goto(`${ADMIN}/car-owners/${id}`);
  await admin.getByLabel("Why? Only admins read this").fill("Safety report");
  await admin.getByRole("button", { name: "Put payouts on hold" }).click();
  await expect(admin.getByText(/On hold since/)).toBeVisible();
  await shot(admin, "admin-payout-hold");
  await expectToFitAPhone(admin, ADMIN, [`/car-owners/${id}`]);
  await owner.goto(`${SITE}/share-your-car/payouts`);
  await expect(owner.getByText(/^Your payouts are on hold since/)).toBeVisible();
  await expect(owner.getByText("Safety report")).toHaveCount(0);
  await shot(owner, "car-owner-on-hold");
  await admin.goto(`${ADMIN}/car-sharing/payouts`);
  await expect(admin.getByText("On hold: LKR 4,050")).toBeVisible();
  await shot(admin, "admin-payouts-on-hold");
  await expect(admin.getByRole("button", { name: "Make the list for the bank" })).toHaveCount(0);
  await admin.getByRole("link", { name: "Payouts of this owner" }).click();
  await admin.getByRole("button", { name: "Let payouts go on" }).click();
  await expect(admin.getByRole("button", { name: "Put payouts on hold" })).toBeVisible();
  await admin.goto(`${ADMIN}/car-sharing/payouts`);
  await admin.getByRole("button", { name: "Make the list for the bank" }).click();
  const list = admin.getByRole("listitem").filter({ has: admin.getByRole("button", { name: "The bank has paid all" }) }).first();
  await list.getByLabel("Number from the bank").fill("BANK-77");
  await list.getByRole("button", { name: "The bank has paid all" }).click();
  await expect(admin.getByRole("row", { name: /LKR 4,050/ }).first()).toContainText("Received");
  await admin.goto(`${ADMIN}/payouts/${statement}`);
  await expect(admin.getByRole("columnheader", { name: "Car", exact: true })).toBeVisible();

  await owner.goto(`${SITE}/share-your-car/payouts`);
  await expect(owner.getByText("In your bank")).toBeVisible();
  await shot(owner, "car-owner-payouts");
  await owner.locator('a[href^="/share-your-car/payouts/"]').click();
  await expect(owner.getByText(/^PO-/)).toBeVisible();
  await expect(owner.getByText("LKR 4,050").first()).toBeVisible();
  await shot(owner, "car-owner-statement");
  await expectToFitAPhone(owner, SITE, ["/share-your-car/earnings", "/share-your-car/payouts", `/share-your-car/payouts/${statement}`]);
  await expectToFitAPhone(admin, ADMIN, ["/car-sharing/payouts", `/payouts/${statement}`]);
  await admin.context().close();
});
