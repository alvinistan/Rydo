import { expect } from "@playwright/test";
import { test } from "./accessible";
import { buy, publishTrip } from "./car-trip";
import { loginWithSms, query } from "./people";
import { close } from "./ready-car";
import { expectToFitAPhone } from "./registration";
import { shot } from "./trip-on-sale";

const SITE = "http://localhost:5173";

test.afterEach(close);

test("a passenger follows a shared car and shares the trip with family", async ({ page: owner, browser }) => {
  test.setTimeout(120_000);
  const { ride, trip } = await publishTrip(owner);
  const passenger = await (await browser.newContext({ permissions: ["clipboard-read", "clipboard-write"] })).newPage();
  const phone = await loginWithSms(passenger, SITE);
  query(`UPDATE users SET full_name = 'Priya Selvan' WHERE phone = '${phone}'`);
  const booking = await buy(passenger, trip);
  await passenger.getByRole("link", { name: "Follow the car" }).click();
  await expect(passenger.getByText("The car appears here when the owner starts it.", { exact: false })).toBeVisible();
  await passenger.getByRole("button", { name: "Make a link" }).click();
  await passenger.getByRole("button", { name: "Copy the link" }).click();
  await expect(passenger.getByRole("button", { name: "Copied" })).toBeVisible();
  const link = await passenger.evaluate(() => navigator.clipboard.readText());
  expect(link).toContain(`${SITE}/follow-car#`);
  // Somebody without an account
  const family = await (await browser.newContext()).newPage();
  await family.goto(link);
  await expect(family.getByRole("heading", { name: "A trip somebody shared with you" })).toBeVisible();

  // All pages change by themselves when the car is on the road
  query(`ALTER TABLE cs_trips DISABLE TRIGGER USER; ALTER TABLE cs_trip_stops DISABLE TRIGGER USER;
    UPDATE cs_trips SET departs_at = now() - interval '2 hours', arrives_at = now() + interval '6 hours' WHERE id = '${trip}';
    UPDATE cs_trip_stops s SET planned_at = CASE WHEN s.allows_pickup THEN t.departs_at ELSE t.arrives_at END FROM cs_trips t WHERE t.id = s.trip_id AND t.id = '${trip}';
    ALTER TABLE cs_trips ENABLE TRIGGER USER; ALTER TABLE cs_trip_stops ENABLE TRIGGER USER`);
  await owner.goto(SITE + ride);
  await owner.getByRole("button", { name: "Start this trip" }).click();
  await owner.getByRole("button", { name: "Yes" }).click();
  await expect(owner.getByText("Your passengers cannot see the car yet.", { exact: false })).toBeVisible();
  await expect(passenger.getByRole("heading", { name: "Your car is on the way" })).toBeVisible();
  const at = (latitude: number, longitude: number) =>
    query(`INSERT INTO cs_locations (trip_id, recorded_at, geo, accuracy_m) VALUES ('${trip}', clock_timestamp(), ST_MakePoint(${longitude}, ${latitude})::geography, 8)`);
  at(7.0, 79.88);
  for (const page of [passenger, family]) {
    await expect(page.getByText(/^Updated \d+ seconds ago$/)).toBeVisible();
    await expect(page.getByText(/^\d+ min late$/)).toBeVisible();
    await expect(page.getByText(/^About \d+ km left$/)).toBeVisible();
  }
  await expect(owner.getByText("Passengers can see you")).toBeVisible();
  await expect(family.getByRole("heading", { name: "Priya is on the way to Jaffna" })).toBeVisible();
  await expect(family.getByText("Selvan")).toHaveCount(0);
  const car = family.locator("[data-van]");
  const before = await car.getAttribute("cy");
  at(8.4, 80.3);
  await expect(car).not.toHaveAttribute("cy", before!);
  await expect(family.getByText("On time")).toBeVisible();
  await expect(passenger.getByText("On time")).toBeVisible();
  await shot(passenger, "car-track-passenger");
  await shot(family, "car-track-family");
  await shot(owner, "car-track-owner");
  await expectToFitAPhone(family, SITE, [new URL(link).pathname + new URL(link).hash]);
  await expectToFitAPhone(passenger, SITE, [`${booking}/track`]);

  // The link ends when the passenger stops it, and the page of the family notices by itself
  await passenger.getByRole("button", { name: "Stop sharing" }).click();
  await expect(passenger.getByRole("button", { name: "Make a link" })).toBeVisible();
  await expect(family.getByRole("heading", { name: "This link does not work any more." })).toBeVisible({ timeout: 20_000 });

  await owner.goto(SITE + ride);
  await owner.getByRole("button", { name: "Finish this trip" }).click();
  await owner.getByRole("button", { name: "Yes" }).click();
  await expect(owner.getByText("Trip finished")).toBeVisible();
  await expect(passenger.getByText("This trip has ended.")).toBeVisible();
  await passenger.context().close();
  await family.context().close();
});
