import { readFileSync } from "node:fs";
import { type Browser, expect, type Page } from "@playwright/test";
import { test } from "./accessible";
import { loginAsAdmin, loginWithSms, query } from "./people";
import { ADMIN, decide, expectToFitAPhone, menu, upload } from "./registration";
import { day, shot, tripOnSale } from "./trip-on-sale";

const PASSENGER = "http://localhost:5173";
const OWNER = "http://localhost:5174";

const visitor = async (browser: Browser) => (await browser.newContext()).newPage();

async function book(page: Page, trip: string) {
  await page.goto(`${PASSENGER}/my-trips`);
  await expect(page.getByRole("heading", { name: "What is your mobile number?" })).toBeVisible();
  await loginWithSms(page);
  await page.goto(`${PASSENGER}/trips/${trip}/book?seats=3`);
  await page.getByLabel("Full name").fill("Paying Person");
  await page.getByRole("radio", { name: "Man", exact: true }).check();
  await page.getByRole("button", { name: "Continue to payment" }).click();
  await page.getByRole("checkbox", { name: "I understand that my van may change" }).check();
  await page.getByRole("button", { name: "Pay LKR 4,800" }).click();
  await page.getByRole("button", { name: "Payment works" }).click();
  await expect(page.getByRole("heading", { name: "Your seats are booked" })).toBeVisible();
}

test("a company is paid after the trip, once the money of the passengers has arrived", async ({ browser }) => {
  test.setTimeout(150_000);
  const owner = await visitor(browser);
  const trip = tripOnSale(await loginWithSms(owner, OWNER), day(175 + (Math.floor(Date.now() / 1000) % 20)));
  const company = query(`SELECT owner_id FROM trips WHERE id = '${trip.id}'`);
  // Paid every day, without waiting after the trip, for this company only
  query(`INSERT INTO business_rules (rule_key, owner_id, value, effective, reason) VALUES ('PAYOUT', '${company}',
    '{"frequency": "DAILY", "minimumAmount": 0, "hoursAfterTrip": 0, "automatic": false}', tstzrange(now(), NULL), 'End-to-end test')`);

  await owner.goto(`${OWNER}/earnings`);
  await expect(owner.getByText("We can pay you only after your bank account is approved.")).toBeVisible();
  await owner.getByRole("link", { name: "Go to my bank account" }).click();
  await upload(owner, "BANK_PROOF");
  await owner.getByLabel("Bank", { exact: true }).selectOption({ index: 1 });
  await owner.getByLabel("Branch", { exact: true }).fill("Jaffna");
  await owner.getByLabel("Branch code, 3 digits").fill("001");
  await owner.getByLabel("Account number").fill(`10${Date.now()}`);
  await owner.getByLabel("Name on the account").fill("Trip Owner");
  await owner.getByRole("button", { name: "Send for checking" }).click();
  await expect(owner.getByText("Being checked", { exact: true })).toBeVisible();
  const admin = await visitor(browser);
  await loginAsAdmin(admin);
  await decide(admin, "bank-accounts", trip.company, "Approve");

  await book(await visitor(browser), trip.id);
  const booking = query(`SELECT reference FROM bookings WHERE trip_id = '${trip.id}'`);
  await menu(owner, "Earnings and payouts");
  const waiting = owner.getByRole("row", { name: /Colombo – Jaffna/ });
  await expect(waiting).toContainText("Trip not finished");
  await expect(waiting).toContainText("LKR 4,320");
  query(`UPDATE trips SET departs_at = now(), arrives_at = now() + interval '8 hours', occupied = tstzrange(now(), now() + interval '9 hours') WHERE id = '${trip.id}'`);
  await owner.goto(`${OWNER}/trips/${trip.id}`);
  await owner.getByRole("button", { name: "Start this trip" }).click();
  await owner.getByRole("button", { name: "Finish this trip" }).click();
  await expect(owner.getByText("Finished", { exact: true }).first()).toBeVisible();
  await menu(owner, "Earnings and payouts");
  await expect(waiting).toContainText("Card money on its way");
  await shot(owner, "owner-earnings-waiting");

  // The payment company sends the money late, less its fee
  query(`UPDATE payments SET created_at = now() - interval '9 days' WHERE booking_id = (SELECT id FROM bookings WHERE reference = '${booking}')`);
  await admin.goto(ADMIN);
  await admin.getByRole("link", { name: "See the list: Payments late in reaching your bank" }).click();
  await expect(admin.getByRole("listitem").filter({ hasText: booking }).getByText("Late", { exact: true })).toBeVisible();
  await admin.getByRole("link", { name: "Money received" }).click();
  await admin.getByRole("checkbox", { name: booking }).check();
  await admin.getByLabel("Number on the bank statement").fill(`GW-${booking}`);
  await admin.getByLabel("Fee of the payment company, LKR").fill("158.40");
  await admin.getByLabel("Amount in your bank, LKR").fill("4,800");
  await expect(admin.getByText("It should be LKR 4,641.60.")).toBeVisible();
  await expect(admin.getByRole("button", { name: "Record it" })).toBeDisabled();
  await admin.getByLabel("Amount in your bank, LKR").fill("4,641.60");
  await shot(admin, "admin-deposits");
  // Today's payout run is over, so it is made to run once more
  query("DELETE FROM payout_runs WHERE run_on = (now() AT TIME ZONE 'Asia/Colombo')::date");
  await admin.getByRole("button", { name: "Record it" }).click();
  await expect(admin.getByRole("row", { name: new RegExp(`GW-${booking}`) })).toContainText("LKR 4,641.60");
  query("DELETE FROM payout_runs WHERE run_on = (now() AT TIME ZONE 'Asia/Colombo')::date");
  await admin.goto(`${ADMIN}/bookings/${booking}/money`);
  await expect(admin.getByRole("row", { name: new RegExp(`GW-${booking}`) })).toContainText("LKR 158.40");
  await shot(admin, "admin-payment");
  // The admin approves the statement and hands the list to the bank
  await expect.poll(() => query(`SELECT count(*) FROM settlements WHERE owner_id = '${company}'`), { timeout: 20_000 }).toBe("1");
  await admin.getByRole("link", { name: "Payouts", exact: true }).click();
  const statement = query(`SELECT id FROM settlements WHERE owner_id = '${company}'`);
  await admin.goto(`${ADMIN}/payouts/${statement}`);
  await admin.getByRole("button", { name: "Approve" }).click();
  await expect(admin.getByText("Ready", { exact: true })).toBeVisible();
  await admin.goto(`${ADMIN}/payouts`);
  await shot(admin, "admin-payouts");
  await admin.getByRole("button", { name: "Make the list for the bank" }).click();
  const list = admin.getByRole("listitem").filter({ has: admin.getByRole("button", { name: "Download" }) }).first();
  const file = admin.waitForEvent("download");
  await list.getByRole("button", { name: "Download" }).click();
  expect(readFileSync(await (await file).path(), "utf8")).toContain("4320.00");

  // The bank sends the money back, and the second try works
  await admin.goto(`${ADMIN}/payouts/${statement}`);
  await admin.getByLabel("Why the bank sent it back").fill("Name does not match");
  await admin.getByRole("button", { name: "The bank sent it back" }).click();
  await expect(admin.getByText("Name does not match")).toBeVisible();
  await owner.reload();
  await expect(owner.getByText("The bank sent this money back.", { exact: false })).toBeVisible();
  await admin.getByRole("button", { name: "Send again" }).click();
  await expect(admin.getByText("Ready", { exact: true })).toBeVisible();
  await admin.goto(`${ADMIN}/payouts`);
  await admin.getByRole("button", { name: "Make the list for the bank" }).click();
  await expect(list.getByText("0 of", { exact: false })).toBeVisible();
  await list.getByLabel("Number from the bank").fill("BANK-42");
  await list.getByRole("button", { name: "The bank has paid all" }).click();
  await expect(admin.getByRole("row", { name: trip.company })).toContainText("Received");
  await shot(admin, "admin-payouts-paid");

  await owner.reload();
  await expect(owner.getByText("In your bank")).toBeVisible();
  await shot(owner, "owner-earnings");
  await owner.getByRole("link", { name: /Payout on/ }).click();
  await expect(owner.getByText(/^PO-/)).toBeVisible();
  await expect(owner.getByText("LKR 4,320").first()).toBeVisible();
  const report = owner.waitForEvent("download");
  await owner.getByRole("button", { name: "Download report" }).click();
  expect(readFileSync(await (await report).path(), "utf8")).toContain('"Colombo – Jaffna"');
  await shot(owner, "owner-statement");

  await expectToFitAPhone(owner, OWNER, ["/earnings", new URL(owner.url()).pathname]);
  await expectToFitAPhone(admin, ADMIN, ["/deposits", "/payouts", `/payouts/${statement}`, `/bookings/${booking}/money`]);
});
