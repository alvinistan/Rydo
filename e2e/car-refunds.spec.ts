import { expect, type Page, test } from "@playwright/test";
import { loginAsAdmin, loginWithSms } from "./people";
import { close, day, open, place, readyCar } from "./ready-car";
import { expectToFitAPhone } from "./registration";

const SITE = "http://localhost:5173";

test.afterEach(close);

async function buy(page: Page, trip: string | undefined) {
  await page.goto(`${SITE}/cars/${trip}`);
  await page.getByRole("button", { name: ", Free" }).first().click();
  await page.getByRole("link", { name: "Book these seats" }).click();
  await page.getByLabel("Full name").fill("Priya Selvan");
  await page.getByRole("button", { name: "Continue to payment" }).click();
  await page.getByRole("button", { name: "Pay LKR 4,500" }).click();
  await page.getByRole("button", { name: "Payment works" }).click();
  await expect(page.getByRole("heading", { name: "Your ticket" })).toBeVisible();
  return new URL(page.url()).pathname;
}

test("paid seats in a shared car are given up by the passenger and by the owner", async ({ page: owner, browser }) => {
  test.setTimeout(90_000);
  const plate = readyCar(await loginWithSms(owner, SITE));
  open();
  await owner.goto(`${SITE}/share-your-car/trips/new`);
  await place(owner, "From", "Colombo");
  await place(owner, "To", "Jaffna");
  await owner.getByLabel("Date", { exact: true }).fill(day(7));
  await owner.getByLabel("Leaves at", { exact: true }).fill("07:00");
  await owner.getByRole("radio", { name: plate }).check();
  await owner.getByLabel("Seats you offer").fill("3");
  await owner.getByLabel("Price for a seat, LKR").fill("4500");
  await owner.getByRole("button", { name: "Publish trip" }).click();
  await expect(owner.getByText("0 of 3 seats booked")).toBeVisible();
  const ride = new URL(owner.url()).pathname;
  const trip = ride.split("/").at(-1);

  // The passenger sees what comes back before cancelling
  const guest = await (await browser.newContext()).newPage();
  await loginWithSms(guest, SITE);
  const first = await buy(guest, trip);
  await owner.goto(`${SITE}/share-your-car/trips`);
  await owner.getByRole("link", { name: "Earnings with my car" }).click();
  await expect(owner.getByText("LKR 4,050").first()).toBeVisible();
  await expect(owner.getByText("Paid seats: 1. LKR 4,500, less LKR 450 commission")).toBeVisible();
  await expectToFitAPhone(owner, SITE, ["/share-your-car/earnings"]);
  await guest.getByRole("link", { name: "Cancel this booking" }).click();
  await expect(guest.getByRole("heading", { name: "Cancel this booking?" })).toBeVisible();
  await expectToFitAPhone(guest, SITE, [`${first}/cancel`]);
  await guest.goto(`${SITE}${first}/cancel`);
  await guest.getByRole("button", { name: "Cancel and refund LKR 4,500" }).click();
  await expect(guest.getByText("You cancelled the booking")).toBeVisible();
  await expect(guest.getByText("Test only.", { exact: false })).toBeVisible();
  await expectToFitAPhone(guest, SITE, [first]);
  await owner.reload();
  await expect(owner.getByText("Nobody has paid for a seat yet.")).toBeVisible();

  // The seat is on sale again. This time the owner cancels
  const second = await buy(guest, trip);
  await owner.goto(SITE + ride);
  await owner.getByRole("button", { name: "Cancel trip" }).click();
  await expect(owner.getByText("They all get the whole price back", { exact: false })).toBeVisible();
  await owner.getByRole("button", { name: "Yes" }).click();
  await expect(owner.getByText("Cancelled", { exact: true })).toBeVisible();
  await guest.goto(`${SITE}/my-car-rides`);
  await guest.getByRole("link", { name: "See the refund" }).first().click();
  await expect(guest).toHaveURL(SITE + second);
  await expect(guest.getByText("The owner cancelled the trip")).toBeVisible();
  await guest.context().close();

  // The admin sees both among the refunds
  const admin = await (await browser.newContext()).newPage();
  await loginAsAdmin(admin);
  await admin.goto("http://localhost:5175/refunds");
  await expect(admin.getByText("CS-", { exact: false }).nth(1)).toBeVisible();
  await admin.context().close();
});
