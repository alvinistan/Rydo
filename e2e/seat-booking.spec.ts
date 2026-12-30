import { expect, type Page, test } from "@playwright/test";
import { loginWithSms, query } from "./people";
import { readyCompany } from "./ready-company";

const PASSENGER = "http://localhost:5173";

const day = (days: number) => new Intl.DateTimeFormat("en-CA", { timeZone: "Asia/Colombo" }).format(Date.now() + days * 86_400_000);
const shot = async (page: Page, name: string) => {
  if (process.env.SHOTS) await page.screenshot({ path: `${process.env.SHOTS}/${name}.png`, fullPage: true });
};

async function choose(page: Page, label: string, words: string, name: string) {
  await page.getByRole("combobox", { name: label, exact: true }).click();
  await page.getByRole("combobox", { name: label, exact: true }).fill(words);
  await page.getByRole("option", { name }).first().click();
}

/** A trip on sale. Selling itself has its own test. */
function tripOnSale(phone: string, date: string) {
  query(`INSERT INTO users (full_name, phone, locale) VALUES ('Trip Owner', '${phone}', 'en')`);
  const names = readyCompany(phone);
  const id = query(`
    WITH company AS (SELECT o.id, o.user_id FROM owners o JOIN users u ON u.id = o.user_id WHERE u.phone = '${phone}'),
    van AS (SELECT v.id, l.id AS layout FROM vehicles v JOIN company c ON c.id = v.owner_id JOIN vehicle_seat_layouts l ON l.vehicle_id = v.id),
    ends AS (SELECT (SELECT id FROM locations WHERE name_en = 'Colombo' AND geo IS NOT NULL) AS a, (SELECT id FROM locations WHERE name_en = 'Jaffna' AND geo IS NOT NULL) AS b,
             ('${date} 09:00'::timestamp AT TIME ZONE 'Asia/Colombo') AS leaves)
    INSERT INTO trips (reference, owner_id, product_type, vehicle_id, origin_id, destination_id, departs_at, arrives_at, occupied, declared_mode,
        passenger_seats, layout_id, seat_price, whole_vehicle_price, status, created_by)
      SELECT 'TR-E2E${phone.slice(-6)}', c.id, 'RETURN_TRIP', van.id, a, b, leaves, leaves + interval '8 hours',
        tstzrange(leaves, leaves + interval '9 hours'), 'FLEXIBLE', 9, van.layout, 4800, 38000, 'DRAFT', c.user_id
      FROM company c, van, ends RETURNING id`);
  query(`
    INSERT INTO trip_stops (trip_id, stop_no, location_id, allows_pickup, allows_dropoff, planned_at)
      SELECT id, 1, origin_id, true, false, departs_at FROM trips WHERE id = '${id}' UNION ALL
      SELECT id, 2, destination_id, false, true, arrives_at FROM trips WHERE id = '${id}';
    INSERT INTO trip_seats (trip_id, seat_no, passenger_seats, label, ladies_designated) SELECT '${id}', n, 9, n::text, n = 1 FROM generate_series(1, 9) n;
    INSERT INTO trip_assignments (trip_id, owner_id, driver_id, occupied, assigned_by)
      SELECT t.id, t.owner_id, d.id, t.occupied, t.created_by FROM trips t JOIN drivers d ON d.owner_id = t.owner_id WHERE t.id = '${id}';
    UPDATE trips SET status = 'PUBLISHED' WHERE id = '${id}'`);
  return { id, ...names };
}

test("a passenger finds a van, books two seats, pays and gets tickets", async ({ page }) => {
  test.setTimeout(120_000);
  // A day of its own, because trips of earlier runs stay in the database.
  const date = day(20 + (Math.floor(Date.now() / 1000) % 60));
  const trip = tripOnSale(`+9476${String(Date.now()).slice(-7)}`, date);

  await page.goto(PASSENGER);
  await page.getByRole("button", { name: "Car Sharing" }).click();
  await expect(page.getByText("Car Sharing opens soon.")).toBeVisible();
  await expect(page.getByRole("link", { name: "Share your car" })).toBeVisible();
  await page.getByRole("button", { name: "Seat Reservation" }).click();
  await page.getByRole("button", { name: "Find seats" }).click();
  await expect(page.getByText("Choose two different places.")).toBeVisible();
  await choose(page, "From", "colo", "Colombo");
  await choose(page, "To", "யாழ்", "Jaffna");
  await page.getByLabel("Date", { exact: true }).fill(date);
  await page.getByLabel("Passengers").fill("2");
  await shot(page, "home");
  await page.getByRole("button", { name: "Find seats" }).click();

  await expect(page.getByRole("heading", { level: 1 })).toContainText("Colombo to Jaffna");
  const card = page.getByRole("link").filter({ hasText: trip.company });
  await expect(card).toContainText("LKR 4,800");
  await page.getByRole("checkbox", { name: "Non-AC" }).check();
  await expect(card).toHaveCount(0);
  await page.getByRole("button", { name: "Remove the filters" }).click();
  await shot(page, "results");
  // The address keeps the search
  await page.reload();
  await expect(page.getByRole("combobox", { name: "To", exact: true })).toHaveValue("Jaffna");
  await card.click();

  // Seat 1 is for women. A third choice takes the place of the first.
  await expect(page.getByRole("button", { name: "Seat 1, Ladies" })).toBeVisible();
  await page.getByRole("button", { name: "Seat 5, Free" }).click();
  await page.getByRole("button", { name: "Seat 1, Ladies" }).click();
  await page.getByRole("button", { name: "Seat 2, Free" }).click();
  await expect(page.getByRole("button", { name: "Seat 5, Free" })).toBeVisible();
  await expect(page.getByText("LKR 9,600")).toBeVisible();
  await expect(page.getByText("Your booking may be transferred to another suitable van operating on the same route and date", { exact: false })).toBeVisible();
  await shot(page, "seats");
  await page.getByRole("button", { name: "Continue", exact: true }).click();

  // Login comes here, and leads back to the same step
  await loginHere(page);
  await expect(page.getByRole("heading", { name: "Who is travelling?" })).toBeVisible();
  await page.getByRole("button", { name: "Continue to payment" }).click();
  await expect(page.getByText("This seat can be booked for a woman only.", { exact: false })).toBeVisible();
  await page.getByRole("checkbox", { name: "This seat is for a woman" }).check();
  for (const [i, name] of ["Priya Test", "Arun Test"].entries()) {
    await page.getByLabel("Full name").nth(i).fill(name);
    await page.getByLabel("Mobile number").nth(i).fill("077 555 0142");
  }
  await shot(page, "people");
  await page.getByRole("button", { name: "Continue to payment" }).click();

  await expect(page.getByRole("timer")).toContainText(/7:\d\d/);
  await expect(page.getByRole("button", { name: "Tick the box above to pay" })).toBeDisabled();
  await page.getByRole("checkbox", { name: "I understand that my van may change" }).check();
  await shot(page, "pay");
  await page.getByRole("button", { name: "Pay LKR 9,600" }).click();
  await page.getByRole("button", { name: "Payment fails" }).click();
  await expect(page.getByText("The payment did not work.", { exact: false })).toBeVisible();
  await page.getByRole("button", { name: "Pay LKR 9,600" }).click();
  await page.getByRole("button", { name: "Payment works" }).click();

  await expect(page.getByRole("heading", { name: "Your seats are booked" })).toBeVisible();
  await expect(page.getByText(`Van ${trip.plate}, driver ${trip.driver}`)).toBeVisible();
  await expect(page.getByText(/^TK-/).filter({ visible: true })).toHaveCount(2);
  await expect(page.getByText("Priya Test")).toBeVisible();
  await shot(page, "tickets");
  expect(query(`SELECT string_agg(seat_no || state, ',' ORDER BY seat_no) FROM trip_seats WHERE trip_id = '${trip.id}' AND state <> 'AVAILABLE'`)).toBe("1BOOKED,2BOOKED");
  const booking = new URL(page.url()).pathname;

  // Another booking is held and then given up
  await page.goto(`${PASSENGER}/trips/${trip.id}`);
  await expect(page.getByRole("button", { name: "Seat 2, Booked" })).toBeDisabled();
  await page.getByRole("button", { name: "Seat 9, Free" }).click();
  await page.getByRole("button", { name: "Continue", exact: true }).click();
  await page.getByLabel("Full name").fill("Priya Test");
  await page.getByRole("button", { name: "Continue to payment" }).click();
  await expect(page.getByRole("timer")).toBeVisible();
  const unpaid = new URL(page.url()).pathname;
  await page.goto(`${PASSENGER}/my-trips`);
  await expect(page.getByText("Not paid yet")).toBeVisible();
  await shot(page, "my-trips");

  // Every page fits a phone in every language
  await page.setViewportSize({ width: 360, height: 740 });
  const places = new URLSearchParams({ from: query("SELECT id FROM locations WHERE name_en = 'Colombo' AND geo IS NOT NULL"), to: query("SELECT id FROM locations WHERE name_en = 'Jaffna' AND geo IS NOT NULL"), date, people: "1" });
  for (const path of ["/", `/trips?${places}`, `/trips/${trip.id}`, `/trips/${trip.id}/book?seats=1,8`, unpaid, booking, "/my-trips"]) {
    await page.goto(`${PASSENGER}${path}`);
    await expect(page.locator("main h1").first()).toBeVisible();
    await expect(page.getByText("Loading")).toHaveCount(0);
    for (const language of ["ta", "si", "en"]) {
      await page.locator("header select").selectOption(language);
      const overflow = await page.evaluate(() => document.documentElement.scrollWidth - document.documentElement.clientWidth);
      expect(overflow, `${path} ${language}`).toBe(0);
      if (language === "ta") await shot(page, `phone-ta-${path.split("?")[0]?.split("/").pop()?.slice(0, 8) || "home"}`);
    }
  }
  await page.goto(`${PASSENGER}${unpaid}`);
  await page.getByRole("button", { name: "Give up these seats" }).click();
  await expect(page.getByText("Cancelled")).toBeVisible();

  // A hold that runs out
  await page.goto(`${PASSENGER}/trips/${trip.id}/book?seats=9`);
  await page.getByLabel("Full name").fill("Priya Test");
  await page.getByRole("button", { name: "Continue to payment" }).click();
  await expect(page.getByRole("timer")).toBeVisible();
  query(`UPDATE seat_holds SET expires_at = now() WHERE trip_id = '${trip.id}' AND status = 'ACTIVE'`);
  await page.reload();
  await expect(page.getByRole("heading", { name: "Your time is over" })).toBeVisible();
});

async function loginHere(page: Page) {
  await expect(page.getByRole("heading", { name: "What is your mobile number?" })).toBeVisible();
  await loginWithSms(page);
}
