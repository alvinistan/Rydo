import { expect } from "@playwright/test";
import { test } from "./accessible";
import { loginWithSms, query, release } from "./people";
import { close, day, open, place, readyCar } from "./ready-car";
import { expectToFitAPhone } from "./registration";

const PASSENGER = "http://localhost:5173";

test.afterEach(close);

test("a passenger books seats in a shared car, pays and gets one ticket", async ({ page, browser }) => {
  test.setTimeout(60_000);
  const ownerPhone = await loginWithSms(page, PASSENGER);
  const plate = readyCar(ownerPhone);
  open();
  await page.goto(`${PASSENGER}/share-your-car/trips/new`);
  await place(page, "From", "Colombo");
  await place(page, "To", "Jaffna");
  await page.getByLabel("Date", { exact: true }).fill(day(5));
  await page.getByLabel("Leaves at", { exact: true }).fill("07:00");
  await page.getByRole("radio", { name: plate }).check();
  await page.getByLabel("Seats you offer").fill("3");
  await page.getByLabel("Price for a seat, LKR").fill("4500");
  await page.getByRole("button", { name: "Publish trip" }).click();
  await expect(page.getByText("0 of 3 seats booked")).toBeVisible();
  await expect(page.getByText("Nobody has paid for a seat yet.")).toBeVisible();
  const ride = new URL(page.url()).pathname;
  const trip = ride.split("/").at(-1);

  // The owner cannot sit in as a passenger
  await page.goto(`${PASSENGER}/cars/${trip}`);
  await page.getByRole("button", { name: ", Available" }).first().click();
  await page.getByRole("link", { name: "Book these seats" }).click();
  await page.getByLabel("Full name").fill("Test Owner");
  await page.getByRole("radio", { name: "Man", exact: true }).check();
  await page.getByRole("button", { name: "Continue to payment" }).click();
  await expect(page.getByText("You cannot book a seat in your own car.")).toBeVisible();

  const guest = await (await browser.newContext()).newPage();
  const guestPhone = await loginWithSms(guest, PASSENGER);
  await guest.goto(`${PASSENGER}/cars/${trip}`);
  await expect(guest.getByRole("button", { name: "Book these seats" })).toBeDisabled();
  const choose = async (count: number) => {
    for (let i = 0; i < count; i++) await guest.getByRole("button", { name: ", Available" }).first().click();
    await guest.getByRole("link", { name: "Book these seats" }).click();
  };

  // Seats held, then given back
  await choose(1);
  const checkout = new URL(guest.url());
  await guest.getByLabel("Full name").fill("First Passenger");
  await guest.getByRole("radio", { name: "Man", exact: true }).check();
  await guest.getByRole("button", { name: "Continue to payment" }).click();
  await expect(guest.getByText("LKR 4,500").first()).toBeVisible();
  await page.goto(PASSENGER + ride);
  await expect(page.getByText("Seats that somebody is paying for now: 1")).toBeVisible();
  await guest.getByRole("button", { name: "Give up these seats" }).click();
  await expect(guest.getByRole("heading", { name: "My car rides" })).toBeVisible();

  // Two seats, both names needed, paid
  await guest.goto(`${PASSENGER}/cars/${trip}`);
  await choose(2);
  await guest.getByRole("button", { name: "Continue to payment" }).click();
  await expect(guest.getByText("Enter the full name.").first()).toBeVisible();
  await guest.getByLabel("Full name").first().fill("First Passenger");
  await guest.getByLabel("Full name").nth(1).fill("Second Passenger");
  await guest.getByLabel("Mobile number").nth(1).fill("0771234567");
  await guest.getByRole("radio", { name: "Man", exact: true }).nth(0).check();
  await guest.getByRole("radio", { name: "Man", exact: true }).nth(1).check();
  await guest.getByRole("button", { name: "Continue to payment" }).click();
  await expect(guest.getByText("LKR 9,000").first()).toBeVisible();
  const pay = new URL(guest.url()).pathname;
  await expectToFitAPhone(guest, PASSENGER, [`/cars/${trip}`, checkout.pathname + checkout.search, pay]);
  await guest.goto(PASSENGER + pay);
  await guest.getByRole("button", { name: "Pay LKR 9,000" }).click();
  await guest.getByRole("button", { name: "Payment works" }).click();
  await expect(guest.getByRole("heading", { name: "Your ticket" })).toBeVisible();
  await expect(guest.locator("main")).toContainText(plate);
  const booking = new URL(guest.url()).pathname;
  await expectToFitAPhone(guest, PASSENGER, [booking, "/my-car-rides"]);

  // The owner sees who comes, and cannot take the trip away from them
  await page.goto(PASSENGER + ride);
  await expect(page.getByText("2 of 3 seats booked")).toBeVisible();
  await expect(page.getByText("Second Passenger")).toHaveCount(0);
  await expect(page.getByText("You see names, phone numbers and places from", { exact: false })).toBeVisible();
  release(trip ?? "", "cs_trip_id");
  await page.reload();
  await expect(page.getByText("Second Passenger")).toBeVisible();
  await page.getByLabel("Up to 3").fill("1");
  await expect(page.getByRole("button", { name: "Change the seats" })).toBeDisabled();
  await expect(page.getByText("Enter a number from 2 to 3.")).toBeVisible();
  await page.getByRole("button", { name: "Take off sale and change" }).click();
  await expect(page.getByText("Passengers have asked for this trip", { exact: false })).toBeVisible();
  await expectToFitAPhone(page, PASSENGER, [ride]);

  await guest.goto(`${PASSENGER}/my-trips`);
  await guest.getByRole("link", { name: "My car rides" }).click();
  await guest.getByRole("link", { name: "Show my ticket" }).click();
  await expect(guest).toHaveURL(PASSENGER + booking);
  expect(query(`SELECT count(*) FROM payments p JOIN cs_bookings b ON b.id = p.cs_booking_id JOIN users u ON u.phone = '${guestPhone}' WHERE p.booking_id IS NULL AND b.trip_id = '${trip}' AND p.status = 'SUCCESS'`)).toBe("1");
  await guest.context().close();
});
