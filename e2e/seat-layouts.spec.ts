import { type Browser, expect, type Locator, type Page } from "@playwright/test";
import { test } from "./accessible";
import { loginAsAdmin, loginWithSms, query } from "./people";
import { readyCompany } from "./ready-company";
import { ADMIN, expectToFitAPhone, menu } from "./registration";
import { choose, day, shot } from "./trip-on-sale";

const PASSENGER = "http://localhost:5173";
const OWNER = "http://localhost:5174";

const visitor = async (browser: Browser) => (await browser.newContext()).newPage();
const fact = (page: Page | Locator, name: string) => page.locator("dt", { hasText: new RegExp(`^${name}$`) }).locator("xpath=following-sibling::dd[1]");

/** The admin check of a van has its own test. */
function approve(plate: string) {
  query(`
    UPDATE vehicles SET verification_status = 'VERIFIED', document_passenger_seats = 10, verified_passenger_seats = 10, document_count_includes_driver = false
      WHERE registration_number = '${plate}';
    INSERT INTO vehicle_documents (vehicle_id, document_type, storage_key, content_type, expires_on, status, uploaded_by)
      SELECT v.id, kind, 'e2e/' || v.id || '/' || kind, 'image/jpeg', CASE WHEN kind <> 'REGISTRATION' THEN current_date + 300 END, 'ACCEPTED', o.user_id
      FROM vehicles v JOIN owners o ON o.id = v.owner_id, unnest(ARRAY['REGISTRATION','INSURANCE','REVENUE_LICENCE']) kind WHERE v.registration_number = '${plate}'`);
}

// A step that does not work is reported soon, not after the whole time
test.use({ actionTimeout: 15_000 });

test("a company chooses the seats of a van and of one trip, and nobody can book the others", async ({ page, browser }) => {
  test.setTimeout(180_000);
  const phone = await loginWithSms(page, OWNER);
  const { company } = readyCompany(phone);
  const plate = `PX-${phone.slice(-4)}`;
  const date = day(100 + (Math.floor(Date.now() / 1000) % 60));

  // The van: ten seats, or seven with the last row closed
  await page.goto(`${OWNER}/vehicles`);
  await page.getByLabel("Brand").selectOption("Toyota");
  await page.getByLabel("Model", { exact: true }).selectOption({ index: 1 });
  const variant = page.getByLabel("Model code");
  if ((await variant.inputValue()) === "") await variant.selectOption({ index: 1 });
  await page.getByLabel("Year").fill("2015");
  await page.getByLabel("Registration number").fill(plate);
  await page.getByLabel("Passenger seats on the registration").fill("10");
  await expect(page.getByText("10 available, 0 unavailable")).toBeVisible();
  await shot(page, "layout-standard");
  await page.getByRole("radio", { name: "Bus-style van" }).check();
  await expect(page.getByText("7 available, 3 unavailable")).toBeVisible();
  await shot(page, "layout-bus");
  await page.getByRole("button", { name: "Save", exact: true }).click();
  await expect(page.getByRole("heading", { level: 1, name: plate })).toBeVisible();
  await expect(page.getByRole("button", { name: "Seat 10, Unavailable" })).toBeVisible();
  await shot(page, "van-layout");
  const van = new URL(page.url()).pathname;
  approve(plate);

  // The trip: one more seat closed, only here
  await page.goto(`${OWNER}/new-return-trip`);
  await choose(page, "From", "colo", "Colombo");
  await choose(page, "To", "jaffna", "Jaffna");
  await page.getByLabel("Date", { exact: true }).fill(date);
  await page.getByLabel("Leaves at").fill("09:00");
  await page.getByLabel("Arrives at").fill("17:00");
  await page.getByLabel("Price for a seat, LKR").fill("2000");
  await page.getByLabel("Price for the full van, LKR").fill("38000");
  await page.getByRole("radio", { name: plate }).check();
  await page.getByLabel("Driver", { exact: true }).selectOption({ index: 1 });
  await expect(page.getByText("7 available, 3 unavailable").first()).toBeVisible();
  await page.getByRole("button", { name: "Seat 7, Free" }).click();
  await expect(page.getByText("6 available, 4 unavailable").first()).toBeVisible();
  await expect(page.getByText("LKR 12,000")).toBeVisible();
  await shot(page, "trip-form-seats");
  await page.getByRole("button", { name: "Publish trip" }).click();
  await expect(page.getByRole("heading", { level: 1, name: "Colombo → Jaffna" })).toBeVisible();
  const id = new URL(page.url()).pathname.split("/").pop() ?? "";
  const panel = page.getByRole("region", { name: "Seats available on this trip" });
  await expect(fact(panel, "Available seats")).toHaveText("6");
  await expect(fact(panel, "Unavailable seats")).toHaveText("4");

  // A passenger sees them crossed out and books the front seat
  const passenger = await visitor(browser);
  await passenger.goto(`${PASSENGER}/trips/${id}`);
  await expect(passenger.getByRole("button", { name: "Seat 7, Unavailable" })).toBeDisabled();
  await expect(passenger.getByRole("button", { name: "Seat 10, Unavailable" })).toBeDisabled();
  await passenger.getByRole("button", { name: "Seat 1, Free" }).click();
  await shot(passenger, "passenger-seats");
  await passenger.getByRole("button", { name: "Continue", exact: true }).click();
  await loginWithSms(passenger);
  await passenger.getByLabel("Full name").fill("Front Person");
  await passenger.getByRole("radio", { name: "Man", exact: true }).check();
  await passenger.getByRole("button", { name: "Continue to payment" }).click();
  await passenger.getByRole("checkbox", { name: "I understand that my van may change" }).check();
  await passenger.getByRole("button", { name: "Pay LKR 2,000" }).click();
  await passenger.getByRole("button", { name: "Payment works" }).click();
  await expect(passenger.getByRole("heading", { name: "Your seats are booked" })).toBeVisible();
  // The address of the next step cannot be used for an unavailable seat either
  await passenger.goto(`${PASSENGER}/trips/${id}/book?seats=7`);
  await passenger.getByLabel("Full name").fill("Front Person");
  await passenger.getByRole("radio", { name: "Man", exact: true }).check();
  await passenger.getByRole("button", { name: "Continue to payment" }).click();
  await expect(passenger.getByRole("alert").first()).toBeVisible();
  expect(query(`SELECT string_agg(seat_no || state, ',' ORDER BY seat_no) FROM trip_seats WHERE trip_id = '${id}' AND state <> 'AVAILABLE'`)).toBe("1BOOKED,7BLOCKED,8BLOCKED,9BLOCKED,10BLOCKED");

  // The company opens seat 7 again. The booked seat stays as it is.
  await page.reload();
  await expect(fact(panel, "Booked seats")).toHaveText("1");
  await expect(fact(panel, "Remaining seats")).toHaveText("5");
  await expect(page.getByRole("button", { name: "Seat 1, Booked" })).toBeDisabled();
  await page.getByRole("button", { name: "Seat 7, Unavailable" }).click();
  await page.getByRole("button", { name: "Save the seats" }).click();
  await expect(fact(panel, "Remaining seats")).toHaveText("6");
  await shot(page, "owner-trip-seats");
  await passenger.goto(`${PASSENGER}/trips/${id}`);
  await expect(passenger.getByRole("button", { name: "Seat 7, Free" })).toBeEnabled();
  await expect(passenger.getByRole("button", { name: "Seat 1, Booked" })).toBeDisabled();
  // The van itself is as before
  expect(query(`SELECT count(*) FROM vehicle_seat_layouts l JOIN vehicles v ON v.id = l.vehicle_id WHERE v.registration_number = '${plate}'`)).toBe("1");

  // The admin sees the seats, who changed them, and the layout of the van
  const admin = await visitor(browser);
  await loginAsAdmin(admin);
  await menu(admin, "Van trips and seats");
  await admin.getByLabel("Date", { exact: true }).fill(date);
  await admin.getByLabel("Company, van or reference").fill(plate);
  await shot(admin, "admin-trips");
  await admin.getByRole("link", { name: /^Colombo – Jaffna/ }).click();
  await expect(admin.getByText(company)).toBeVisible();
  await expect(fact(admin, "Remaining seats")).toHaveText("6");
  await expect(admin.getByText("Unavailable from the start: 7, 8, 9, 10.")).toBeVisible();
  await expect(admin.getByText("Unavailable before: 7, 8, 9, 10. After: 8, 9, 10.")).toBeVisible();
  await shot(admin, "admin-trip-seats");
  await admin.getByRole("link", { name: "Seat layout" }).click();
  await expect(admin.getByText("7 available, 3 unavailable")).toBeVisible();
  await shot(admin, "admin-van");

  await expectToFitAPhone(page, OWNER, [van, `/trips/${id}`]);
  await shot(page, "owner-trip-seats-phone");
  await expectToFitAPhone(passenger, PASSENGER, [`/trips/${id}`]);
  await shot(passenger, "passenger-seats-phone");
  await expectToFitAPhone(admin, ADMIN, ["/trips", `/trips/${id}/seats`]);
});
