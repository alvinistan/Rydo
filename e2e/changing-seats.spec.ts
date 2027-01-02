import { type Browser, expect } from "@playwright/test";
import { test } from "./accessible";
import { loginWithSms, query } from "./people";
import { day, putOnSale, shot, tripOnSale } from "./trip-on-sale";

const PASSENGER = "http://localhost:5173";

test("a passenger moves the seat to another date, holds the ticket and uses the token", async ({ browser }: { browser: Browser }) => {
  test.setTimeout(120_000);
  const phone = `+9477${String(Date.now()).slice(-7)}`;
  const first = 100 + (Math.floor(Date.now() / 1000) % 20);
  const trip = tripOnSale(phone, day(first));
  const cheap = putOnSale(phone, day(first + 30), "B");
  const dear = putOnSale(phone, day(first + 60), "C");
  query(`UPDATE trips SET seat_price = 4000 WHERE id = '${cheap}'; UPDATE trips SET seat_price = 5500 WHERE id = '${dear}'`);

  const page = await (await browser.newContext({ viewport: { width: 360, height: 740 } })).newPage();
  const fits = async () => {
    for (const language of ["ta", "si", "en"]) {
      await page.locator("header select").selectOption(language);
      expect(await page.evaluate(() => document.documentElement.scrollWidth - document.documentElement.clientWidth), language).toBe(0);
    }
  };
  await page.goto(`${PASSENGER}/my-trips`);
  await expect(page.getByRole("heading", { name: "What is your mobile number?" })).toBeVisible();
  await loginWithSms(page);
  await page.goto(`${PASSENGER}/trips/${trip.id}/book?seats=3`);
  await page.getByLabel("Full name").fill("Moving Person");
  await page.getByRole("radio", { name: "Man", exact: true }).check();
  await page.getByRole("button", { name: "Continue to payment" }).click();
  await page.getByRole("checkbox", { name: "I understand that my van may change" }).check();
  await page.getByRole("button", { name: "Pay LKR 4,800" }).click();
  await page.getByRole("button", { name: "Payment works" }).click();
  await expect(page.getByRole("heading", { name: "Your seats are booked" })).toBeVisible();

  // To a cheaper trip: the rest goes back
  await page.getByRole("link", { name: "Move, hold or cancel" }).click();
  await expect(page.getByText("You get 100% back now")).toBeVisible();
  await fits();
  await shot(page, "change");
  await page.getByRole("link", { name: "Move my seats" }).click();
  await page.getByLabel("New date").fill(day(first + 30));
  await expect(page.getByRole("radio")).toHaveCount(1);
  await expect(page.getByText("LKR 800")).toBeVisible();
  await fits();
  await shot(page, "change-trips");
  await page.getByRole("button", { name: "Move my seats" }).click();
  await expect(page.getByRole("heading", { name: "Your seats are moved" })).toBeVisible();
  expect(query(`SELECT state FROM trip_seats WHERE trip_id = '${trip.id}' AND seat_no = 3`)).toBe("AVAILABLE");
  expect(query(`SELECT r.amount::int || ' ' || r.reason FROM refunds r JOIN payments p ON p.id = r.payment_id JOIN bookings b ON b.id = p.booking_id WHERE b.trip_id = '${trip.id}'`)).toBe("800 PRICE_DIFFERENCE");
  await shot(page, "change-done");

  // Hold the ticket
  await page.getByRole("link", { name: "Move, hold or cancel" }).click();
  await page.getByRole("link", { name: "Hold my ticket" }).click();
  await expect(page.getByText("The token is valid for 6 months.", { exact: false })).toBeVisible();
  await fits();
  await shot(page, "hold");
  await page.getByRole("button", { name: "Hold my ticket" }).click();
  await expect(page.getByText("On hold")).toBeVisible();
  await fits();
  await shot(page, "hold-token");
  const token = (await page.getByText(/^RH-/).innerText()).trim();

  // Use it for a dearer trip: the passenger pays the rest
  await page.getByRole("link", { name: "My trips" }).last().click();
  await expect(page.getByRole("heading", { name: "Held tickets" })).toBeVisible();
  await shot(page, "my-trips-held");
  await page.getByRole("link", { name: "Use a ticket token" }).click();
  await page.getByLabel("Token number").fill("RH-AAAA-AAAA");
  await page.getByRole("button", { name: "Find vans" }).click();
  await expect(page.getByRole("alert")).toHaveText("We do not find this token in your account.");
  await page.getByLabel("Token number").fill(token.toLowerCase());
  await page.getByRole("button", { name: "Find vans" }).click();
  await page.getByLabel("New date").fill(day(first + 60));
  await fits();
  await page.getByRole("button", { name: "Pay LKR 1,500 and book" }).click();
  await page.getByRole("checkbox", { name: "I understand that my van may change" }).check();
  await shot(page, "hold-pay");
  await page.getByRole("button", { name: "Pay LKR 1,500" }).click();
  await page.getByRole("button", { name: "Payment works" }).click();
  await expect(page.getByRole("heading", { name: "Your seats are moved" })).toBeVisible();
  expect(query(`SELECT status FROM ticket_holds WHERE token = '${token}'`)).toBe("USED");
  await page.goto(`${PASSENGER}/tokens/${token}`);
  await expect(page.getByText("Used", { exact: true })).toBeVisible();
});
