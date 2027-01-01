import { expect, type Page } from "@playwright/test";
import { test } from "./accessible";
import { loginAsAdmin, loginWithSms, query } from "./people";
import { expectToFitAPhone } from "./registration";
import { day, shot, tripOnSale } from "./trip-on-sale";

const PASSENGER = "http://localhost:5173";
const OWNER = "http://localhost:5174";
const ADMIN = "http://localhost:5175";

test("a company sees only how many women and men travel until an admin releases the details", async ({ page: owner, browser }) => {
  test.setTimeout(120_000);
  const visitor = async () => (await browser.newContext()).newPage();
  const trip = tripOnSale(await loginWithSms(owner, OWNER), day(160 + (Math.floor(Date.now() / 1000) % 20)));
  const guest = await visitor();
  await loginWithSms(guest, PASSENGER);
  await guest.goto(`${PASSENGER}/trips/${trip.id}/book?seats=1,4`);
  for (const [i, [name, gender]] of ([["Meena Hidden", "Woman"], ["Arun Hidden", "Man"]] as const).entries()) {
    await guest.getByLabel("Full name").nth(i).fill(name);
    await guest.getByLabel("Mobile number").nth(i).fill("0775550142");
    await guest.getByRole("radio", { name: gender, exact: true }).nth(i).check();
  }
  await shot(guest, "privacy-booking");
  await guest.getByRole("button", { name: "Continue to payment" }).click();
  await guest.getByRole("checkbox", { name: "I understand that my van may change" }).check();
  await guest.getByRole("button", { name: "Pay LKR 9,600" }).click();
  await guest.getByRole("button", { name: "Payment works" }).click();
  await expect(guest.getByRole("heading", { name: "Your seats are booked" })).toBeVisible();

  // Nothing that the browser of the company receives holds a name or a number
  const heard: string[] = [];
  const listen = async (page: Page) =>
    page.on("response", (answer) => {
      if (answer.url().includes("/api/v1/")) void answer.text().then((text) => heard.push(text), () => undefined);
    });
  await listen(owner);
  await owner.goto(`${OWNER}/trips/${trip.id}`);
  const panel = owner.getByText("You see names, phone numbers and places from", { exact: false });
  await expect(panel).toBeVisible();
  await expect(owner.getByText("Women", { exact: true })).toBeVisible();
  await shot(owner, "privacy-owner-before");
  await owner.goto(`${OWNER}/bookings`);
  await expect(owner.getByRole("row").filter({ hasText: "Passenger, seats: 2" })).toHaveCount(1);
  expect(heard.join()).toContain("SCHEDULED");
  expect(heard.join()).not.toMatch(/Hidden|775550142/);

  const admin = await visitor();
  await loginAsAdmin(admin);
  await admin.goto(`${ADMIN}/passenger-information`);
  await admin.getByLabel("Trip number or owner").fill(trip.company);
  await expect(admin.getByText("Passengers: 2 · Women: 1 · Men: 1", { exact: false })).toBeVisible();
  await expect(admin.getByText("Scheduled for automatic release")).toHaveCount(1);
  await shot(admin, "privacy-admin");
  await admin.getByRole("button", { name: "Hours before departure: 6" }).click();
  await admin.getByRole("button", { name: "Save" }).click();
  await expect(admin.getByText("On, 6 hours before departure").first()).toBeVisible();
  await admin.getByRole("button", { name: "Hours before departure: 4" }).click();
  await admin.getByRole("button", { name: "Save" }).click();
  await expect(admin.getByText("On, 4 hours before departure").first()).toBeVisible();
  await admin.getByRole("button", { name: /^Release Passenger Details/ }).click();
  await admin.getByRole("button", { name: "Release Passenger Details", exact: true }).click();
  await expect(admin.getByText("Manually released", { exact: true })).toBeVisible();
  await shot(admin, "privacy-admin-released");
  await expectToFitAPhone(admin, ADMIN, ["/passenger-information"]);

  await owner.goto(`${OWNER}/trips/${trip.id}`);
  await expect(owner.getByText("Meena Hidden")).toBeVisible();
  await expect(owner.getByText("+94775550142").first()).toBeVisible();
  await shot(owner, "privacy-owner-after");
  expect(query(`SELECT count(*) FROM notifications WHERE code = 'PASSENGERS_RELEASED' AND link_id = '${trip.id}'`)).not.toBe("0");
  await guest.context().close();
  await admin.context().close();
});
