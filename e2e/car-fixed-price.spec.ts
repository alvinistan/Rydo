import { expect, type Page } from "@playwright/test";
import { test } from "./accessible";
import { publishTrip } from "./car-trip";
import { loginAsAdmin, loginWithSms, query, release } from "./people";
import { close } from "./ready-car";
import { expectToFitAPhone } from "./registration";
import { shot } from "./trip-on-sale";

const SITE = "http://localhost:5173";
const ADMIN = "http://localhost:5175";
const BARGAIN = /your own price|price offer|lower price|negotiat|counter/i;

test.afterEach(close);

async function expectNoBargaining(page: Page) {
  await expect(page.getByRole("heading").first()).toBeVisible();
  await expect(page.locator("body")).not.toContainText(BARGAIN);
}

test("a passenger books two seats directly at the fixed price of the owner", async ({ page: owner, browser }) => {
  test.setTimeout(120_000);
  const { ride, trip } = await publishTrip(owner);
  await expectNoBargaining(owner);

  const guest = await (await browser.newContext()).newPage();
  await loginWithSms(guest, SITE);
  await guest.goto(`${SITE}/cars/${trip}`);
  await guest.getByRole("button", { name: ", Available" }).first().click();
  await guest.getByRole("button", { name: ", Available" }).first().click();
  await expect(guest.getByText("LKR 9,000")).toBeVisible();
  await expectNoBargaining(guest);
  await shot(guest, "car-fixed-seats");
  await guest.getByRole("link", { name: "Book these seats" }).click();
  await guest.getByLabel("Full name").nth(0).fill("Priya Selvan");
  await guest.getByLabel("Full name").nth(1).fill("Arun Selvan");
  await guest.getByLabel("Mobile number").nth(1).fill("0771234567");
  await guest.getByRole("radio", { name: "Man", exact: true }).nth(0).check();
  await guest.getByRole("radio", { name: "Man", exact: true }).nth(1).check();

  // A browser that asks for its own price is refused, and nothing is held
  const address = "**/api/v1/car-sharing/bookings";
  await guest.route(address, (route) => route.continue({ postData: JSON.stringify({ ...route.request().postDataJSON(), seatPrice: 1000 }) }));
  await guest.getByRole("button", { name: "Continue to payment" }).click();
  await expect(guest.getByText("The price of this trip is different.", { exact: false })).toBeVisible();
  expect(query(`SELECT count(*) FROM cs_bookings WHERE trip_id = '${trip}'`)).toBe("0");
  await guest.unroute(address);

  await guest.getByRole("button", { name: "Continue to payment" }).click();
  await guest.getByRole("button", { name: "Pay LKR 9,000" }).click();
  await guest.getByRole("button", { name: "Payment works" }).click();
  await expect(guest.getByRole("heading", { name: "Your ticket" })).toBeVisible();
  const booking = new URL(guest.url()).pathname.split("/").at(-1);
  expect(query(`SELECT seat_price::int || ' ' || (offer_id IS NULL) FROM cs_bookings WHERE id = '${booking}'`)).toBe("4500 true");

  // The owner sees who has paid, once it is released
  release(trip ?? "", "cs_trip_id");
  await owner.goto(SITE + ride);
  await expect(owner.getByText("2 of 3 seats booked")).toBeVisible();
  await expect(owner.getByText("Arun Selvan")).toBeVisible();
  await guest.goto(`${SITE}/my-car-rides`);
  await expectNoBargaining(guest);

  // The old pages are gone
  for (const page of ["/car-offers", `/cars/${trip}/offer`]) {
    await guest.goto(SITE + page);
    await expect(guest.getByRole("link", { name: "Go to the home page" })).toBeVisible();
  }
  await owner.goto(`${SITE}/share-your-car/offers`);
  await expect(owner.getByRole("link", { name: "Go to the home page" })).toBeVisible();

  const admin = await (await browser.newContext()).newPage();
  await loginAsAdmin(admin);
  for (const page of ["/car-sharing/trips", "/car-sharing/bookings", `/car-sharing/bookings/${booking}`, "/business-rules?for=CAR_SHARING"]) {
    await admin.goto(ADMIN + page);
    await expectNoBargaining(admin);
  }
  await admin.goto(`${ADMIN}/car-sharing/offers`);
  await expect(admin.getByRole("link", { name: "Go to the home page" })).toBeVisible();
  await guest.context().close();
  await admin.context().close();
});

test("the page of a car owner shows first what matters", async ({ page: owner }) => {
  const { trip } = await publishTrip(owner);
  const plate = query(`SELECT v.registration_number FROM cs_trips t JOIN vehicles v ON v.id = t.vehicle_id WHERE t.id = '${trip}'`);
  query(`UPDATE vehicle_documents SET expires_on = current_date + 20 WHERE document_type = 'REVENUE_LICENCE'
    AND vehicle_id = (SELECT id FROM vehicles WHERE registration_number = '${plate}')`);
  await owner.goto(`${SITE}/share-your-car`);
  await expect(owner.getByRole("heading", { level: 1 })).toHaveText(/^Hello, /);
  await expect(owner.getByRole("link", { name: "Your rating" })).toContainText("No reviews yet");
  await expect(owner.getByRole("link", { name: "Next payout" })).toContainText("LKR 0");
  await expect(owner.getByRole("link", { name: `Revenue licence, ${plate} ends on` })).toBeVisible();
  await expectNoBargaining(owner);
  await shot(owner, "car-dashboard");
  await expectToFitAPhone(owner, SITE, ["/share-your-car"]);
});
