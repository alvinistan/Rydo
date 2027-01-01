import { expect } from "@playwright/test";
import { test } from "./accessible";
import { buy, publishTrip } from "./car-trip";
import { loginAsAdmin, loginWithSms, query, release } from "./people";
import { close } from "./ready-car";
import { expectToFitAPhone } from "./registration";
import { shot } from "./trip-on-sale";

const SITE = "http://localhost:5173";
const ADMIN = "http://localhost:5175";

test.afterEach(close);

test("a passenger and a car owner rate each other after the trip", async ({ page: owner, browser }) => {
  test.setTimeout(150_000);
  const { ride, trip } = await publishTrip(owner);
  const passenger = await (await browser.newContext()).newPage();
  const phone = await loginWithSms(passenger, SITE);
  query(`UPDATE users SET full_name = 'Meena Ravi' WHERE phone = '${phone}'`);
  const booking = await buy(passenger, trip);
  await expect(passenger.getByRole("link", { name: "Rate this ride" })).toBeHidden();

  // The day of the trip
  query(`ALTER TABLE cs_trips DISABLE TRIGGER USER; UPDATE cs_trips SET departs_at = now() - interval '1 hour', arrives_at = now() + interval '6 hours' WHERE id = '${trip}'; ALTER TABLE cs_trips ENABLE TRIGGER USER`);
  release(trip, "cs_trip_id");
  await owner.goto(SITE + ride);
  await owner.getByRole("button", { name: "Start this trip" }).click();
  await owner.getByRole("button", { name: "Yes" }).click();
  await owner.getByRole("button", { name: "Finish this trip" }).click();
  await owner.getByRole("button", { name: "Yes" }).click();
  await expect(owner.getByText("Trip finished").first()).toBeVisible();

  await passenger.goto(`${SITE}/my-car-rides`);
  await passenger.getByRole("link", { name: "Rate this ride" }).click();
  await expect(passenger.getByRole("button", { name: "Send review" })).toBeDisabled();
  await passenger.getByRole("radio", { name: "4 of 5 stars, Good" }).check({ force: true });
  await passenger.getByLabel("Tell others more, if you like").fill("Safe driving and a clean car.");
  await shot(passenger, "car-review-write");
  await expectToFitAPhone(passenger, SITE, [`${booking}/rate`]);
  await passenger.goto(`${SITE}${booking}/rate`);
  await passenger.getByRole("radio", { name: "4 of 5 stars, Good" }).check({ force: true });
  await passenger.getByLabel("Tell others more, if you like").fill("Safe driving and a clean car.");
  await passenger.getByRole("button", { name: "Send review" }).click();
  await expect(passenger.getByRole("heading", { name: "Your review" })).toBeVisible();
  await expect(passenger.getByText("There is no review from the other person")).toBeVisible();

  // The owner is told, but sees it only after writing one too.
  await owner.goto(`${SITE}/share-your-car/reviews`);
  await expect(owner.getByText("No reviews yet")).toBeVisible();
  await owner.getByRole("link", { name: "Rate Meena R." }).click();
  await owner.getByRole("radio", { name: "5 of 5 stars, Excellent" }).check({ force: true });
  await owner.getByRole("button", { name: "Send review" }).click();
  await expect(owner.getByText("Safe driving and a clean car.")).toBeVisible();
  await owner.getByRole("link", { name: "Reviews" }).click();
  await expect(owner.getByText("4.0 (reviews: 1)")).toBeVisible();
  await expect(owner.getByText("Good: 1")).toBeVisible();
  await shot(owner, "car-review-owner");
  await expectToFitAPhone(owner, SITE, ["/share-your-car/reviews"]);
  await passenger.reload();
  await expect(passenger.getByRole("img", { name: "5 of 5 stars" })).toBeVisible();

  // Others see it before they book. Another trip of the same owner is on sale.
  query(`ALTER TABLE cs_trips DISABLE TRIGGER USER; ALTER TABLE cs_bookings DISABLE TRIGGER USER;
    UPDATE cs_trips SET status = 'PUBLISHED', started_at = NULL, completed_at = NULL, departs_at = now() + interval '3 days', arrives_at = now() + interval '3 days 8 hours' WHERE id = '${trip}';
    ALTER TABLE cs_trips ENABLE TRIGGER USER; ALTER TABLE cs_bookings ENABLE TRIGGER USER`);
  await passenger.goto(`${SITE}/cars/${trip}`);
  await expect(passenger.getByText("4.0 (reviews: 1)")).toBeVisible();
  await passenger.getByRole("link", { name: "See the owner and the reviews" }).click();
  await expect(passenger.getByText("Safe driving and a clean car.")).toBeVisible();
  await expect(passenger.getByText("Cancelled by owner")).toBeVisible();
  await shot(passenger, "car-review-profile");
  await expectToFitAPhone(passenger, SITE, [`/cars/${trip}/owner`]);

  const admin = await (await browser.newContext()).newPage();
  await loginAsAdmin(admin);
  await admin.goto(`${ADMIN}/car-sharing/reviews`);
  const hide = admin.getByRole("button", { name: /^Hide: Meena Ravi about the car owner/ }).first();
  await hide.click();
  await admin.getByLabel("Why do you hide it? Only the team sees it.").fill("Test");
  await admin.getByRole("button", { name: "Hide", exact: true }).click();
  await expect(admin.getByText("Hidden", { exact: true })).toBeVisible();
  await shot(admin, "car-review-admin");
  await expectToFitAPhone(admin, ADMIN, ["/car-sharing/reviews"]);
  await passenger.goto(`${SITE}/cars/${trip}/owner`);
  await expect(passenger.getByText("Safe driving and a clean car.")).toBeHidden();
  await expect(passenger.getByText("No reviews yet").first()).toBeVisible();
  await passenger.context().close();
  await admin.context().close();
});
