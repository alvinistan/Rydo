import { expect, type Page } from "@playwright/test";
import { loginWithSms } from "./people";
import { day, open, place, readyCar } from "./ready-car";

const SITE = "http://localhost:5173";

/** Buys the first free seat for LKR 4,500 and returns the page of the booking. */
export async function buy(page: Page, trip: string | undefined) {
  await page.goto(`${SITE}/cars/${trip}`);
  await page.getByRole("button", { name: ", Available" }).first().click();
  await page.getByRole("link", { name: "Book these seats" }).click();
  await page.getByLabel("Full name").fill("Priya Selvan");
  await page.getByRole("radio", { name: "Woman", exact: true }).check();
  await page.getByRole("button", { name: "Continue to payment" }).click();
  await page.getByRole("button", { name: "Pay LKR 4,500" }).click();
  await page.getByRole("button", { name: "Payment works" }).click();
  await expect(page.getByRole("heading", { name: "Your ticket" })).toBeVisible();
  return new URL(page.url()).pathname;
}

/** A new owner sells three seats from Colombo to Jaffna in a week. */
export async function publishTrip(owner: Page) {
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
  return { ride, trip };
}
