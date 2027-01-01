import { expect } from "@playwright/test";
import { test } from "./accessible";
import { buy, publishTrip } from "./car-trip";
import { loginWithSms, query, release } from "./people";
import { close } from "./ready-car";
import { expectToFitAPhone } from "./registration";
import { shot } from "./trip-on-sale";

const SITE = "http://localhost:5173";

test.afterEach(close);

test("a passenger and a car owner write to each other", async ({ page: owner, browser }) => {
  test.setTimeout(90_000);
  const { ride, trip } = await publishTrip(owner);
  const guest = await (await browser.newContext()).newPage();
  await loginWithSms(guest, SITE);
  await buy(guest, trip);
  const booking = query(`SELECT id FROM cs_bookings WHERE trip_id = '${trip}'`);

  await guest.goto(`${SITE}/car-bookings/${booking}`);
  await guest.getByRole("link", { name: "Contact the owner" }).click();
  await expect(guest.getByRole("link", { name: /^Call \+94/ })).toBeVisible();
  await guest.getByLabel("Message").fill("We are at the bus stop in front of the bank.");
  await guest.getByRole("button", { name: "Send" }).click();
  await expect(guest.getByText("We are at the bus stop in front of the bank.")).toHaveCount(1);

  // The owner can answer without knowing who it is
  await owner.goto(`${SITE}/share-your-car/messages/${booking}`);
  await expect(owner.getByText("We are at the bus stop in front of the bank.")).toBeVisible();
  await expect(owner.getByText("Priya Selvan")).toHaveCount(0);
  await expect(owner.getByRole("link", { name: /^Call \+94/ })).toHaveCount(0);
  release(trip ?? "", "cs_trip_id");
  await owner.goto(SITE + ride);
  await owner.getByRole("link", { name: /^Contact the passenger/ }).first().click();
  await expect(owner.getByText("We are at the bus stop in front of the bank.")).toBeVisible();
  await owner.getByLabel("Message").fill("I see it. Two minutes.");
  await owner.getByRole("button", { name: "Send" }).click();

  // The answer arrives by itself
  await expect(guest.getByText("I see it. Two minutes.")).toBeVisible({ timeout: 10_000 });
  await shot(guest, "car-contact");
  await expectToFitAPhone(guest, SITE, [`/car-bookings/${booking}/messages`]);
  await expectToFitAPhone(owner, SITE, [`/share-your-car/messages/${booking}`]);
  await guest.context().close();
});
