import { expect } from "@playwright/test";
import { test } from "./accessible";
import { loginAsAdmin, loginWithSms, query } from "./people";
import { expectToFitAPhone } from "./registration";
import { day, shot, tripOnSale } from "./trip-on-sale";

const PASSENGER = "http://localhost:5173";
const OWNER = "http://localhost:5174";
const ADMIN = "http://localhost:5175";

test("a passenger complains, the company answers, and an admin sends money back", async ({ browser }) => {
  test.setTimeout(150_000);
  const phone = `+9476${String(Date.now()).slice(-7)}`;
  const trip = tripOnSale(phone, day(280 + (Math.floor(Date.now() / 1000) % 20)));
  const passenger = await (await browser.newContext()).newPage();
  await passenger.goto(`${PASSENGER}/my-trips`);
  await loginWithSms(passenger);
  await passenger.goto(`${PASSENGER}/trips/${trip.id}/book?seats=3`);
  await passenger.getByLabel("Full name").fill("Priya Complaint");
  await passenger.getByRole("radio", { name: "Man", exact: true }).check();
  await passenger.getByRole("button", { name: "Continue to payment" }).click();
  await passenger.getByRole("checkbox", { name: "I understand that my van may change" }).check();
  await passenger.getByRole("button", { name: /^Pay/ }).click();
  await passenger.getByRole("button", { name: /works|Pay/ }).first().click();
  await passenger.getByRole("link", { name: "Get help" }).click();
  // The trip is over
  query(`UPDATE trips SET status = 'IN_PROGRESS', actual_started_at = now() WHERE id = '${trip.id}'`);
  query(`UPDATE bookings SET status = 'COMPLETED' WHERE trip_id = '${trip.id}'`);
  query(`UPDATE trips SET status = 'COMPLETED', actual_completed_at = now() WHERE id = '${trip.id}'`);
  await passenger.getByRole("link", { name: "A driver or vehicle" }).click();
  await passenger.getByLabel("What happened?").fill("The van was three hours late");
  await passenger.getByRole("button", { name: "Send" }).click();
  await passenger.waitForURL(/\/help\/[0-9a-f-]{36}$/);
  const id = passenger.url().split("/").at(-1);

  const admin = await (await browser.newContext()).newPage();
  await loginAsAdmin(admin);
  await admin.goto(`${ADMIN}/help/${id}`);
  await admin.getByLabel("Answer", { exact: true }).fill("What happened on this trip?");
  await admin.getByLabel("Send it to the company too").check();
  await admin.getByRole("button", { name: "Send", exact: true }).click();
  await expect(admin.getByText(/To both/)).toBeVisible();

  const owner = await (await browser.newContext()).newPage();
  await owner.goto(`${OWNER}/alerts`);
  await loginWithSms(owner, undefined, phone);
  await owner.goto(`${OWNER}/alerts`);
  await owner.getByRole("link", { name: /Question about a complaint/ }).first().click();
  await expect(owner.getByText("What happened on this trip?")).toBeVisible();
  await expect(owner.getByText("The van was three hours late")).toBeHidden();
  await owner.getByLabel("What happened from your side?").fill("We had a flat tyre near Dambulla");
  await owner.getByRole("button", { name: "Send" }).click();
  await expect(owner.getByRole("listitem").filter({ hasText: "We had a flat tyre near Dambulla" })).toBeVisible();
  await shot(owner, "complaint-company");
  await expectToFitAPhone(owner, OWNER, [`/complaints/${id}`]);

  await admin.reload();
  await expect(admin.getByText("We had a flat tyre near Dambulla")).toBeVisible();
  await admin.getByLabel("Refund, LKR").fill("4000");
  await shot(admin, "complaint-admin");
  await expectToFitAPhone(admin, ADMIN, [`/help/${id}`]);
  await admin.getByLabel("Refund, LKR").fill("4000");
  await admin.getByRole("button", { name: "Refund and close" }).click();
  await expect(admin.getByText(/4,000.* goes back to the passenger. The company pays./)).toBeVisible();
  await shot(admin, "complaint-decided");
  await admin.getByRole("link", { name: /^BK-/ }).click();
  await expect(admin.getByText(/Refund after a complaint, paid by/)).toBeVisible();
  await shot(admin, "complaint-money");

  await passenger.goto(`${PASSENGER}/help/${id}`);
  await expect(passenger.getByText("We had a flat tyre near Dambulla")).toBeHidden();
  await passenger.goto(`${PASSENGER}/alerts`);
  await expect(passenger.getByText("We decided about your complaint")).toBeVisible();
  await owner.goto(`${OWNER}/earnings`);
  await expect(owner.getByText(/4,000.* went back after a complaint/)).toBeVisible();
  await shot(owner, "complaint-earnings");
});
