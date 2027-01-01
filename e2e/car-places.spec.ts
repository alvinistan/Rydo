import { expect } from "@playwright/test";
import { test } from "./accessible";
import { publishTrip } from "./car-trip";
import { loginWithSms } from "./people";
import { close, place } from "./ready-car";
import { expectToFitAPhone } from "./registration";
import { shot } from "./trip-on-sale";

const SITE = "http://localhost:5173";

test.afterEach(close);

test("a passenger asks for another place, and the owner agrees", async ({ page: owner, browser }) => {
  test.setTimeout(90_000);
  const { ride, trip } = await publishTrip(owner);
  const guest = await (await browser.newContext()).newPage();
  await loginWithSms(guest, SITE);
  await guest.goto(`${SITE}/cars/${trip}`);
  await guest.getByRole("link", { name: "Ask for another place" }).click();
  await place(guest, "Another place", "Kandy");
  await guest.getByRole("button", { name: "Ask the owner" }).click();
  await expect(guest.getByText("This place is too far from the way of the car.")).toBeVisible();
  await place(guest, "Another place", "Kandana");
  await guest.getByRole("button", { name: "Ask the owner" }).click();
  await expect(guest.getByText("Waiting for an answer")).toBeVisible();

  await owner.goto(SITE + ride);
  await expect(owner.getByText("Passengers ask for another place")).toBeVisible();
  await shot(owner, "car-place-owner");
  await expectToFitAPhone(owner, SITE, [ride]);
  await owner.goto(SITE + ride);
  await owner.getByRole("button", { name: "Yes: Kandana" }).click();
  await expect(owner.getByText("Passengers ask for another place")).toHaveCount(0);
  await expect(owner.getByRole("listitem").filter({ hasText: "Kandana" })).toBeVisible();

  await expect(guest.getByText("The car stops there")).toBeVisible({ timeout: 20_000 });
  await shot(guest, "car-place-passenger");
  await expectToFitAPhone(guest, SITE, [`/cars/${trip}/place`]);
  await guest.goto(`${SITE}/cars/${trip}/place`);
  await guest.getByRole("link", { name: "Book with this place" }).click();
  await expect(guest.getByText("Kandana").first()).toBeVisible();
  await guest.context().close();
});
