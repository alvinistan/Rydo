import { expect } from "@playwright/test";
import { test } from "./accessible";
import { buy, publishTrip } from "./car-trip";
import { loginAsAdmin, loginWithSms, query } from "./people";
import { close } from "./ready-car";
import { expectToFitAPhone } from "./registration";
import { shot } from "./trip-on-sale";

const SITE = "http://localhost:5173";
const ADMIN = "http://localhost:5175";

test.afterEach(close);

test("an admin finds a shared trip, takes it off sale, and cancels it with refunds", async ({ page: owner, browser }) => {
  test.setTimeout(150_000);
  const { ride, trip } = await publishTrip(owner);
  const number = query(`SELECT reference FROM cs_trips WHERE id = '${trip}'`);
  const guest = await (await browser.newContext()).newPage();
  await loginWithSms(guest, SITE);
  const page = await buy(guest, trip);
  const booking = query(`SELECT reference FROM cs_bookings WHERE id = '${page.split("/").at(-1)}'`);

  const admin = await (await browser.newContext()).newPage();
  await loginAsAdmin(admin);
  await admin.goto(`${ADMIN}/car-sharing/trips`);
  await admin.getByLabel("Trip number, owner or number plate").fill(number);
  await expect(admin.getByRole("heading", { level: 2 })).toHaveCount(1);
  await expect(admin.getByText("1 of 3 seats booked")).toBeVisible();
  await admin.getByRole("button", { name: `Hide: ${number}` }).click();
  await admin.getByLabel("Why? The owner sees this.").fill("The price is wrong");
  await admin.getByRole("button", { name: "Hide", exact: true }).click();
  await expect(admin.getByText("Off sale")).toBeVisible();
  await shot(admin, "car-desk-trips");

  // Nobody else can book. The owner reads why, and the passenger keeps the seat.
  await owner.goto(SITE + ride);
  await expect(owner.getByText("The price is wrong")).toBeVisible();
  await expect(owner.getByText("We took this trip off sale.", { exact: false })).toBeVisible();
  await shot(owner, "car-desk-owner");
  await owner.goto(`${SITE}/cars/${trip}`);
  await expect(owner.getByText("This trip cannot be booked any more", { exact: false })).toBeVisible();
  await guest.goto(SITE + page);
  await expect(guest.getByRole("heading", { name: "Your ticket" })).toBeVisible();

  await admin.getByRole("button", { name: `Put on sale again: ${number}` }).click();
  await expect(admin.getByText("On sale", { exact: true })).toBeVisible();
  await admin.getByRole("button", { name: `Cancel and refund: ${number}` }).click();
  await expect(admin.getByText("Everybody gets everything back.", { exact: false })).toBeVisible();
  await admin.getByLabel("Why? The owner sees this.").fill("The car had an accident");
  await admin.getByRole("button", { name: "Cancel and refund", exact: true }).click();
  await expect(admin.getByText("There is nothing here.")).toBeVisible();

  await admin.goto(`${ADMIN}/car-sharing/bookings`);
  await admin.getByLabel("Booking number, passenger or owner").fill(booking);
  await admin.getByLabel("When").selectOption("ENDED");
  await admin.getByRole("link", { name: booking }).click();
  await expect(admin.getByRole("heading", { name: `Record for booking ${booking}` })).toBeVisible();
  await expect(admin.getByText("Commission taken, 10%")).toBeVisible();
  await expect(admin.getByText("Refund for the passenger")).toBeVisible();
  await shot(admin, "car-desk-record");
  await expectToFitAPhone(admin, ADMIN, ["/car-sharing/trips", "/car-sharing/bookings", `/car-sharing/bookings/${booking}`, "/car-sharing/offers"]);

  await owner.goto(SITE + ride);
  await expect(owner.getByText("The car had an accident")).toBeVisible();
  await expectToFitAPhone(owner, SITE, [ride]);
  await guest.reload();
  await expect(guest.getByText("The trip was cancelled")).toBeVisible();
  await guest.context().close();
  await admin.context().close();
});
