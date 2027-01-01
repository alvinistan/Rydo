import { type Browser, expect, type Page } from "@playwright/test";
import { test } from "./accessible";
import { loginAsAdmin, loginWithSms, query, release } from "./people";
import { day, shot, tripOnSale } from "./trip-on-sale";
import { expectToFitAPhone } from "./registration";

const PASSENGER = "http://localhost:5173";
const OWNER = "http://localhost:5174";
const ADMIN = "http://localhost:5175";

const visitor = async (browser: Browser) => (await browser.newContext()).newPage();

/** Books and pays one seat, and returns the address of the booking. */
async function book(page: Page, trip: string, seat: number, name: string) {
  await page.goto(`${PASSENGER}/trips/${trip}/book?seats=${seat}`);
  await page.getByLabel("Full name").fill(name);
  await page.getByRole("radio", { name: "Man", exact: true }).check();
  await page.getByRole("button", { name: "Continue to payment" }).click();
  await page.getByRole("checkbox", { name: "I understand that my van may change" }).check();
  await page.getByRole("button", { name: "Pay LKR 4,800" }).click();
  await page.getByRole("button", { name: "Payment works" }).click();
  await expect(page.getByRole("heading", { name: "Your seats are booked" })).toBeVisible();
  return page.url();
}

test("passengers of a trip with few bookings move to another van and answer", async ({ browser }) => {
  test.setTimeout(150_000);
  const now = String(Date.now());
  const date = day(90 + (Math.floor(Date.now() / 1000) % 60));
  const owner = await visitor(browser);
  const nila = tripOnSale(await loginWithSms(owner, OWNER), date);
  const janaPhone = `+9472${now.slice(-7)}`;
  const jana = tripOnSale(janaPhone, date);
  const sitha = tripOnSale(`+9474${String(Number(now) + 1).slice(-7)}`, date);
  query(`UPDATE trips SET seat_price = 4000 WHERE id = '${jana.id}'`);

  // Three people book at Nila
  const people = await Promise.all([visitor(browser), visitor(browser), visitor(browser)]);
  const bookings: string[] = [];
  for (const [i, page] of people.entries()) {
    await page.goto(`${PASSENGER}/my-trips`);
    await expect(page.getByRole("heading", { name: "What is your mobile number?" })).toBeVisible();
    await loginWithSms(page);
    bookings.push(await book(page, nila.id, i + 3, `Passenger ${i + 1}`));
  }

  // The admin sees the money of the trip
  const admin = await visitor(browser);
  await loginAsAdmin(admin);
  await admin.getByRole("link", { name: "Trips with few bookings", exact: true }).click();
  await admin.getByRole("link", { name: nila.company }).click();
  await admin.getByRole("radio", { name: jana.company }).check();
  await expect(admin.getByText("LKR 2,400")).toBeVisible();
  await shot(admin, "admin-move");

  // The company moves everybody
  release(nila.id);
  await owner.goto(`${OWNER}/trips/${nila.id}`);
  await expect(owner.getByRole("row", { name: /Passenger 1/ })).toContainText("LKR 4,320");
  await shot(owner, "owner-trip");
  await owner.getByRole("link", { name: "Move passengers to another van" }).click();
  await owner.getByRole("radio", { name: jana.company }).check();
  await expect(owner.getByText("LKR 12,960")).toBeVisible();
  await expect(owner.getByText("Who gets the money")).toHaveCount(0);
  await shot(owner, "owner-move");
  await owner.getByRole("button", { name: "Move passengers: 3" }).click();
  await expect(owner.getByText("Not answered yet: 3")).toBeVisible();
  await expect(owner.getByText("This trip is closed.", { exact: false })).toBeVisible();

  // One accepts, one takes another trip, one refuses
  const [first, second, third] = people as [Page, Page, Page];
  await first.goto(`${PASSENGER}/my-trips`);
  await first.getByRole("link", { name: "See the change and answer" }).click();
  await expect(first.getByRole("heading", { name: `You have been moved to ${jana.company}` })).toBeVisible();
  await shot(first, "moved");
  await first.getByRole("button", { name: "OK, show my new ticket" }).click();
  await expect(first.getByText(`Van ${jana.plate}, driver ${jana.driver}`)).toBeVisible();
  await expect(first.getByText(/^TK-/).filter({ visible: true })).toHaveCount(1);

  await second.goto(`${bookings[1]}/move`);
  await second.getByRole("link", { name: "Choose another trip" }).click();
  await second.getByRole("radio", { name: sitha.company }).check();
  await shot(second, "moved-other");
  await second.getByRole("button", { name: "Take this trip" }).click();
  await expect(second.getByRole("heading", { name: "Your new trip is booked" })).toBeVisible();
  await expect(second.getByText(sitha.company)).toBeVisible();

  // Every page fits a phone in every language
  await third.setViewportSize({ width: 360, height: 740 });
  for (const path of ["", "/other", "/refuse"]) {
    await third.goto(`${bookings[2]}/move${path}`);
    await expect(third.locator("main h1").first()).toBeVisible();
    for (const language of ["ta", "si", "en"]) {
      await third.locator("header select").selectOption(language);
      const overflow = await third.evaluate(() => document.documentElement.scrollWidth - document.documentElement.clientWidth);
      expect(overflow, `${path} ${language}`).toBe(0);
    }
  }
  await shot(third, "moved-refuse");
  await third.getByRole("button", { name: "Refund LKR 4,800" }).click();
  await expect(third.getByRole("heading", { name: "You refused the move" })).toBeVisible();

  // Everybody sees the answers, and only the admin sees the money
  await owner.reload();
  await expect(owner.getByRole("row").filter({ hasText: "Accepted" })).toHaveCount(1);
  await expect(owner.getByRole("row").filter({ hasText: "Chose another trip" })).toHaveCount(1);
  await expect(owner.getByRole("row").filter({ hasText: "Refused, gets a refund" })).toHaveCount(1);
  await expect(owner.getByText("Passenger 1")).toHaveCount(0);
  await shot(owner, "owner-moved");
  await admin.goto(`${ADMIN}/transfers/${nila.id}`);
  await expect(admin.getByText("Who gets the money", { exact: false })).toHaveCount(2);
  await shot(admin, "admin-moved");
  await admin.getByRole("link", { name: "Money of this trip" }).click();
  await expect(admin.getByText("The amounts match")).toBeVisible();
  await expect(admin.getByRole("row", { name: new RegExp(jana.company) })).toContainText("LKR 4,000");
  await expect(admin.getByRole("row", { name: new RegExp(sitha.company) })).toContainText("LKR 4,320");
  await expect(admin.getByRole("row", { name: new RegExp(nila.company) })).toContainText("LKR 9,600LKR 960LKR -8,640LKR 0LKR 0Nothing to pay");
  await shot(admin, "admin-trip-money");
  await expectToFitAPhone(admin, ADMIN, ["/", `/trips/${nila.id}/money`]);
  expect(query(`SELECT status FROM trips WHERE id = '${nila.id}'`)).toBe("CANCELLED");
  expect(query(`SELECT string_agg(state, ',' ORDER BY seat_no) FROM trip_seats WHERE trip_id = '${jana.id}' AND state <> 'AVAILABLE'`)).toBe("BOOKED");

  // Jana's driver has no phone today, so the company starts and finishes the trip. Then the platform gets the difference
  const janaOwner = await visitor(browser);
  await loginWithSms(janaOwner, OWNER, janaPhone);
  await janaOwner.goto(`${OWNER}/trips/${jana.id}`);
  await expect(janaOwner.getByRole("button", { name: "Start this trip" })).toBeDisabled();
  await admin.getByRole("navigation").getByRole("link", { name: "Price differences" }).click();
  const difference = admin.getByRole("row", { name: query(`SELECT reference FROM bookings WHERE trip_id = '${jana.id}' AND status = 'CONFIRMED'`) });
  await expect(difference).toContainText("After the trip");
  query(`UPDATE trips SET departs_at = now(), arrives_at = now() + interval '8 hours', occupied = tstzrange(now(), now() + interval '9 hours') WHERE id = '${jana.id}'`);
  await janaOwner.reload();
  await janaOwner.getByRole("button", { name: "Start this trip" }).click();
  await janaOwner.getByRole("button", { name: "Finish this trip" }).click();
  await expect(janaOwner.getByText("Finished", { exact: true }).first()).toBeVisible();
  await shot(janaOwner, "owner-finished");
  await admin.reload();
  await expect(difference).toContainText("LKR 800");
  await shot(admin, "admin-differences");
  await first.goto(`${PASSENGER}/my-trips`);
  await expect(first.getByText("Completed", { exact: true })).toBeVisible();
});
