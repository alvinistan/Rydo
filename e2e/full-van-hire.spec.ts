import { expect, type Page } from "@playwright/test";
import { test } from "./accessible";
import { loginAsAdmin, loginWithSms, query } from "./people";
import { choose, day, shot, tripOnSale } from "./trip-on-sale";

const PASSENGER = "http://localhost:5173";
const OWNER = "http://localhost:5174";
// Days of their own, because trips of earlier runs stay in the database.
const date = day(85 + (Math.floor(Date.now() / 1000) % 60));
const state = (trip: string) => query(`SELECT status FROM trips WHERE id = '${trip}'`);

async function fitsPhone(page: Page, site: string, paths: string[]) {
  await page.setViewportSize({ width: 360, height: 740 });
  for (const path of paths) {
    await page.goto(`${site}${path}`);
    await expect(page.locator("main h1").first()).toBeVisible();
    await expect(page.getByText("Loading")).toHaveCount(0);
    for (const language of ["ta", "si", "en"]) {
      await page.locator("header select").selectOption(language);
      const overflow = await page.evaluate(() => document.documentElement.scrollWidth - document.documentElement.clientWidth);
      expect(overflow, `${path} ${language}`).toBe(0);
      if (language === "ta") await shot(page, `hire-ta-${path.split("?")[0]?.split("/")[1]}`);
    }
  }
  await page.setViewportSize({ width: 1280, height: 800 });
}

test("a passenger hires a full van at its fixed price", async ({ page }) => {
  test.setTimeout(120_000);
  const trip = tripOnSale(`+9475${String(Date.now()).slice(-7)}`, date);
  await page.goto(PASSENGER);
  await page.getByRole("button", { name: "Full Van Hire" }).click();
  await choose(page, "From", "colo", "Colombo");
  await choose(page, "To", "jaff", "Jaffna");
  await page.getByLabel("Date", { exact: true }).fill(date);
  await page.getByLabel("Passengers").fill("7");
  await page.getByRole("button", { name: "Find full vans" }).click();
  const card = page.getByRole("link").filter({ hasText: trip.company });
  await expect(card).toContainText("LKR 38,000");
  await shot(page, "hire-list");
  await card.click();
  await expect(page.getByText("Only your group travels")).toBeVisible();
  await expect(page.getByText("may be transferred", { exact: false })).toHaveCount(0);
  await shot(page, "hire-van");
  await page.getByRole("link", { name: "Hire the full van" }).click();
  await expect(page.getByRole("heading", { name: "What is your mobile number?" })).toBeVisible();
  await loginWithSms(page);

  await page.getByLabel("Full name").fill("Priya Test");
  await page.getByLabel("Passengers").fill("10");
  await page.getByRole("button", { name: "Continue to payment" }).click();
  await expect(page.getByText("This van does not have enough seats.")).toBeVisible();
  await page.getByLabel("Passengers").fill("7");
  await page.getByLabel("How many are women").fill("5");
  await page.getByLabel("How many are men").fill("3");
  await page.getByRole("button", { name: "Continue to payment" }).click();
  await expect(page.getByText("Women and men together cannot be more than the passengers.")).toBeVisible();
  await page.getByLabel("How many are men").fill("2");
  await shot(page, "hire-contact");
  await page.getByRole("button", { name: "Continue to payment" }).click();
  await expect(page.getByRole("timer")).toContainText(/This van is held for 7:\d\d/);
  await expect(page.getByRole("checkbox")).toHaveCount(0);
  await shot(page, "hire-pay");
  await page.getByRole("button", { name: "Pay LKR 38,000" }).click();
  await page.getByRole("button", { name: "Payment works" }).click();
  await expect(page.getByRole("heading", { name: "Your van is booked" })).toBeVisible();
  await expect(page.getByText(/^TK-/).filter({ visible: true })).toHaveCount(1);
  await shot(page, "hire-ticket");
  expect(query(`SELECT count(*) FROM trip_seats WHERE trip_id = '${trip.id}' AND state = 'BOOKED'`)).toBe("9");
  const booking = new URL(page.url()).pathname;

  // Nobody can take a seat of it any more
  await page.goto(`${PASSENGER}/trips/${trip.id}`);
  await expect(page.getByText("This trip cannot be booked any more.", { exact: false })).toBeVisible();
  await fitsPhone(page, PASSENGER, [booking, "/my-trips"]);
});

test("a passenger asks for a price, a company answers, and its unsold seat trip gives way", async ({ page, browser }) => {
  test.setTimeout(180_000);
  // Requests of earlier runs would stand in the same list.
  query("UPDATE private_hire_requests SET status = 'CANCELLED' WHERE status = 'OPEN'");
  const company = await (await browser.newContext()).newPage();
  const phone = await loginWithSms(company, OWNER);
  const trip = tripOnSale(phone, date);

  await page.goto(`${PASSENGER}/full-van`);
  await page.getByRole("link", { name: "Ask owners for a price" }).click();
  await loginWithSms(page);
  await page.getByRole("button", { name: "Send to owners" }).click();
  await expect(page.getByText("Choose two different places.")).toBeVisible();
  await expect(page.getByText("Choose a time at least 3 hours from now.")).toBeVisible();
  await choose(page, "From", "colo", "Colombo");
  await choose(page, "To", "jaff", "Jaffna");
  await page.getByLabel("Date", { exact: true }).fill(date);
  await page.getByLabel("Pickup time").fill("08:00");
  await page.getByLabel("Passengers").fill("8");
  await page.getByLabel("Large bags").fill("4");
  await page.getByLabel("Anything owners should know?").fill("We would like a breakfast stop.");
  await shot(page, "hire-ask");
  await page.getByRole("button", { name: "Send to owners" }).click();
  await expect(page.getByText("No price yet.", { exact: false })).toBeVisible();
  const request = new URL(page.url()).pathname;

  await company.goto(`${OWNER}/full-van-hire`);
  await expect(company.getByText("We would like a breakfast stop.")).toBeVisible();
  await expect(company.getByText("This van also sells seats", { exact: false })).toBeVisible();
  await company.getByRole("button", { name: "Send price" }).click();
  await expect(company.getByRole("alert").first()).toBeVisible();
  await company.getByLabel("Price for the trip, LKR").fill("52,000");
  await company.getByLabel("Waiting included, hours").fill("1");
  await company.getByLabel("Each extra hour, LKR").fill("1,200");
  await expect(company.getByText("LKR 5,200")).toBeVisible();
  await expect(company.getByText("LKR 46,800")).toBeVisible();
  await shot(company, "hire-company");
  await fitsPhone(company, OWNER, ["/full-van-hire"]);
  await company.getByLabel("Price for the trip, LKR").fill("52,000");
  await company.getByLabel("Waiting included, hours").fill("1");
  await company.getByLabel("Each extra hour, LKR").fill("1,200");
  await company.getByRole("button", { name: "Send price" }).click();
  await expect(company.getByText("The customer can accept it until", { exact: false })).toBeVisible();
  expect(state(trip.id)).toBe("PUBLISHED");

  await page.reload();
  await expect(page.getByRole("heading", { name: "Prices for you: 1" })).toBeVisible();
  await expect(page.getByText("LKR 1,200 for each extra waiting hour", { exact: false })).toBeVisible();
  await shot(page, "hire-prices");
  await fitsPhone(page, PASSENGER, [request, "/my-trips", "/hire", "/full-van"]);
  await page.goto(`${PASSENGER}${request}`);
  await page.getByRole("link", { name: "Accept" }).click();
  await page.getByLabel("Full name").fill("Priya Test");
  await page.getByRole("button", { name: "Continue to payment" }).click();
  await expect(page.getByRole("timer")).toBeVisible();
  expect(state(trip.id)).toBe("PAUSED");

  // Given up: the seats go back on sale and the price can still be accepted
  await page.getByRole("button", { name: "Give up this van" }).click();
  await expect(page.getByRole("heading", { name: "My trips" })).toBeVisible();
  expect(state(trip.id)).toBe("PUBLISHED");
  await page.goto(`${PASSENGER}${request}`);
  await page.getByRole("link", { name: "Accept" }).click();
  await page.getByLabel("Full name").fill("Priya Test");
  await page.getByRole("button", { name: "Continue to payment" }).click();
  await page.getByRole("button", { name: "Pay LKR 52,000" }).click();
  await page.getByRole("button", { name: "Payment works" }).click();
  await expect(page.getByRole("heading", { name: "Your van is booked" })).toBeVisible();
  expect(state(trip.id)).toBe("WITHDRAWN");

  await company.reload();
  await expect(company.getByText("The customer hired your van.", { exact: false })).toBeVisible();
  await shot(company, "hire-won");
  await company.goto(`${OWNER}/trips`);
  await expect(company.getByRole("row").filter({ hasText: "Colombo → Jaffna" })).toContainText("Full van");

  await company.goto(`${OWNER}/bookings`);
  const sold = company.getByRole("row").filter({ hasText: "full van" }).first();
  await expect(sold).toContainText("Passenger, full van");
  await expect(sold).toContainText("LKR 52,000");
  await expect(sold).toContainText("LKR 5,200");
  await expect(sold).toContainText("LKR 46,800");
  await expect(sold).toContainText("Confirmed");
  await shot(company, "company-bookings");
  await fitsPhone(company, OWNER, ["/bookings"]);

  // An extra charge: the company asks, and it is paid only after the passenger approves it
  const booking = new URL(page.url()).pathname;
  const hired = query(`SELECT trip_id FROM bookings WHERE id = '${booking.split("/").at(-1)}'`);
  await company.goto(`${OWNER}/trips/${hired}`);
  await expect(company.getByRole("button", { name: "Cancel trip" })).toBeVisible();
  await expect(company.getByRole("button", { name: "Extra charge" })).toHaveCount(0);

  // They are off until an admin switches them on
  const admin = await (await browser.newContext()).newPage();
  await loginAsAdmin(admin);
  await admin.getByRole("link", { name: "Extra charges", exact: true }).click();
  await expect(admin.getByText("Now: Off")).toBeVisible();
  await admin.getByRole("switch", { name: "Companies and drivers can ask for extra charges" }).check();
  await admin.getByLabel("Extra stop: at most, LKR").fill("2,000");
  await shot(admin, "admin-extra-charges");
  await admin.getByRole("button", { name: "Save changes" }).click();
  await expect(admin.getByText("Now: On")).toBeVisible();
  await fitsPhone(admin, "http://localhost:5175", ["/extra-charges"]);
  await company.reload();
  await company.getByRole("button", { name: "Extra charge" }).click();
  await company.getByRole("button", { name: "Send to the passenger" }).click();
  await expect(company.getByText("Choose what it is for", { exact: false })).toBeVisible();
  await company.getByLabel("Extra stop, at most LKR 2,000").check();
  await company.getByLabel("Amount, LKR").fill("1,500");
  await company.getByLabel("Short note for the passenger").fill("One more stop, at Anuradhapura");
  await shot(company, "extra-ask");
  await company.getByRole("button", { name: "Send to the passenger" }).click();
  await expect(company.getByText("Waiting for the passenger")).toBeVisible();
  await fitsPhone(company, OWNER, [`/trips/${hired}`]);

  await page.goto(`${PASSENGER}${booking}`);
  await page.getByRole("link", { name: "See and answer" }).click();
  await expect(page.getByText("LKR 53,500")).toBeVisible();
  await expect(page.getByRole("button", { name: /^Pay/ })).toHaveCount(0);
  await shot(page, "extra-approve");
  const extra = new URL(page.url()).pathname;
  await fitsPhone(page, PASSENGER, [booking, extra]);
  await page.goto(`${PASSENGER}${extra}`);
  await page.getByRole("button", { name: "Approve LKR 1,500" }).click();
  await page.getByRole("button", { name: "Pay LKR 1,500" }).click();
  await page.getByRole("button", { name: "Payment works" }).click();
  await expect(page.getByRole("status").getByText("Paid", { exact: true })).toBeVisible();
  await company.reload();
  await expect(company.getByText("Paid", { exact: true })).toBeVisible();
  await expect(company.getByRole("button", { name: "Take back" })).toHaveCount(0);
  expect(query(`SELECT fare_amount FROM bookings WHERE trip_id = '${hired}'`)).toBe("52000.00");
});
