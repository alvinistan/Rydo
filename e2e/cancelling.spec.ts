import { type Browser, expect, type Page } from "@playwright/test";
import { test } from "./accessible";
import { loginAsAdmin, loginWithSms, query } from "./people";
import { day, shot, tripOnSale } from "./trip-on-sale";

const PASSENGER = "http://localhost:5173";
const OWNER = "http://localhost:5174";

const visitor = async (browser: Browser) => (await browser.newContext()).newPage();

async function book(page: Page, trip: string, seat: number, name: string) {
  await page.goto(`${PASSENGER}/my-trips`);
  await expect(page.getByRole("heading", { name: "What is your mobile number?" })).toBeVisible();
  await loginWithSms(page);
  await page.goto(`${PASSENGER}/trips/${trip}/book?seats=${seat}`);
  await page.getByLabel("Full name").fill(name);
  await page.getByRole("radio", { name: "Man", exact: true }).check();
  await page.getByRole("button", { name: "Continue to payment" }).click();
  await page.getByRole("checkbox", { name: "I understand that my van may change" }).check();
  await page.getByRole("button", { name: "Pay LKR 4,800" }).click();
  await page.getByRole("button", { name: "Payment works" }).click();
  await expect(page.getByRole("heading", { name: "Your seats are booked" })).toBeVisible();
}

test("a passenger cancels, a company cancels, and the money goes back", async ({ browser }) => {
  test.setTimeout(120_000);
  const owner = await visitor(browser);
  const trip = tripOnSale(await loginWithSms(owner, OWNER), day(150 + (Math.floor(Date.now() / 1000) % 20)));
  const [first, second] = [await visitor(browser), await visitor(browser)];
  await book(first, trip.id, 3, "Early Bird");
  await book(second, trip.id, 4, "Late Bird");
  const reference = (person: string) => query(`SELECT b.reference FROM bookings b JOIN booking_passengers p ON p.booking_id = b.id WHERE b.trip_id = '${trip.id}' AND p.full_name = '${person}'`);

  // The passenger sees the terms first
  await first.getByRole("link", { name: "Move, hold or cancel" }).click();
  await first.getByRole("link", { name: "Cancel and get a refund" }).click();
  await expect(first.getByRole("heading", { name: "Cancel this booking?" })).toBeVisible();
  await expect(first.getByText("You get 100% back if you cancel until", { exact: false })).toBeVisible();
  const cancelling = first.url();
  await first.setViewportSize({ width: 360, height: 740 });
  for (const language of ["ta", "si", "en"]) {
    await first.locator("header select").selectOption(language);
    expect(await first.evaluate(() => document.documentElement.scrollWidth - document.documentElement.clientWidth), language).toBe(0);
  }
  await shot(first, "cancel");
  await first.getByRole("button", { name: "Cancel and refund LKR 4,800" }).click();
  await expect(first.getByRole("heading", { name: "Cancelled" })).toBeVisible();
  await expect(first.getByText("Refund approved")).toBeVisible();
  await shot(first, "refund");
  await first.goto(cancelling);
  await expect(first.getByRole("heading", { name: "Cancelled" })).toBeVisible();
  expect(query(`SELECT state FROM trip_seats WHERE trip_id = '${trip.id}' AND seat_no = 3`)).toBe("AVAILABLE");

  // The company cancels the trip with the other passenger
  await owner.goto(`${OWNER}/trips/${trip.id}`);
  await owner.getByRole("button", { name: "Cancel trip" }).click();
  await expect(owner.getByText("They all get the whole price back", { exact: false })).toBeVisible();
  await owner.getByLabel("Reason").fill("Engine");
  await shot(owner, "owner-cancel");
  await owner.getByRole("button", { name: "Cancel trip" }).click();
  await expect(owner.getByText("Cancelled", { exact: true })).toBeVisible();
  await second.reload();
  await expect(second.getByText("The company cancelled the trip")).toBeVisible();
  await expect(second.getByText("LKR 4,800").first()).toBeVisible();

  // The admin sees both refunds, and where the money went
  const admin = await visitor(browser);
  await loginAsAdmin(admin);
  await admin.getByRole("link", { name: "Refunds", exact: true }).click();
  await expect(admin.getByRole("link", { name: reference("Early Bird") })).toBeVisible();
  await shot(admin, "admin-refunds");
  await admin.getByRole("link", { name: reference("Late Bird") }).click();
  await expect(admin.getByRole("row", { name: /Booked with/ })).toContainText("+4,320");
  await expect(admin.getByRole("row", { name: /Refund to the passenger/ })).toContainText("-4,320");
  await shot(admin, "admin-money");
});
