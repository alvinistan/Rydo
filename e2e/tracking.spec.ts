import { expect } from "@playwright/test";
import { test } from "./accessible";
import { loginWithSms, query } from "./people";
import { expectToFitAPhone } from "./registration";
import { day, shot, tripOnSale } from "./trip-on-sale";

const PASSENGER = "http://localhost:5173";

test("a passenger follows the van and shares the trip with family", async ({ browser }) => {
  test.setTimeout(90_000);
  const trip = tripOnSale(`+9477${String(Date.now()).slice(-7)}`, day(230 + (Math.floor(Date.now() / 1000) % 20)));
  const passenger = await (await browser.newContext({ permissions: ["clipboard-read", "clipboard-write"] })).newPage();
  await passenger.goto(`${PASSENGER}/my-trips`);
  await expect(passenger.getByRole("heading", { name: "What is your mobile number?" })).toBeVisible();
  await loginWithSms(passenger);
  await passenger.goto(`${PASSENGER}/trips/${trip.id}/book?seats=3`);
  await passenger.getByLabel("Full name").fill("Priya Travels");
  await passenger.getByRole("radio", { name: "Man", exact: true }).check();
  await passenger.getByRole("button", { name: "Continue to payment" }).click();
  await passenger.getByRole("checkbox", { name: "I understand that my van may change" }).check();
  await passenger.getByRole("button", { name: /^Pay/ }).click();
  await passenger.getByRole("button", { name: /works|Pay/ }).first().click();
  await passenger.getByRole("link", { name: "Follow the van" }).click();
  await expect(passenger.getByText("The trip has not started yet.", { exact: false })).toBeVisible();

  await passenger.getByRole("button", { name: "Make a link" }).click();
  await passenger.getByRole("button", { name: "Copy the link" }).click();
  await expect(passenger.getByRole("button", { name: "Copied" })).toBeVisible();
  const link = await passenger.evaluate(() => navigator.clipboard.readText());
  expect(link).toContain(`${PASSENGER}/follow#`);
  // Somebody without an account
  const family = await (await browser.newContext()).newPage();
  await family.goto(link);
  await expect(family.getByText("The trip has not started yet.", { exact: false })).toBeVisible();

  // Both pages change by themselves when the van is on the road
  query(`
    UPDATE trips SET departs_at = now() - interval '2 hours', arrives_at = now() + interval '6 hours', occupied = tstzrange(now() - interval '2 hours', now() + interval '7 hours') WHERE id = '${trip.id}';
    UPDATE trip_stops s SET planned_at = CASE WHEN stop_no = 1 THEN t.departs_at ELSE t.arrives_at END FROM trips t WHERE t.id = s.trip_id AND t.id = '${trip.id}';
    UPDATE trip_assignments SET status = 'ON_TRIP' WHERE trip_id = '${trip.id}';
    UPDATE trips SET status = 'IN_PROGRESS', actual_started_at = departs_at WHERE id = '${trip.id}'`);
  await expect(passenger.getByRole("heading", { name: "Your van is on the way" })).toBeVisible();
  const at = (latitude: number, longitude: number) =>
    query(`INSERT INTO driver_locations (trip_id, assignment_id, recorded_at, geo, accuracy_m)
      SELECT trip_id, id, clock_timestamp(), ST_MakePoint(${longitude}, ${latitude})::geography, 8 FROM trip_assignments WHERE trip_id = '${trip.id}'`);
  at(7.2, 79.95);
  for (const page of [passenger, family]) {
    await expect(page.getByText(/^Updated \d+ seconds ago$/)).toBeVisible();
    await expect(page.getByText(/^\d+ min late$/)).toBeVisible();
  }
  const van = family.locator("[data-van]");
  const before = await van.getAttribute("cy");
  at(8.4, 80.3);
  await expect(van).not.toHaveAttribute("cy", before!);
  await expect(family.getByText("On time")).toBeVisible();
  await expect(family.getByText("Priya Travels")).toBeHidden();
  await expect(passenger.getByText("On time")).toBeVisible();
  await shot(passenger, "track-passenger");
  await shot(family, "track-family");
  await expectToFitAPhone(family, PASSENGER, [new URL(link).pathname + new URL(link).hash]);
  await shot(family, "track-family-last");
  await expectToFitAPhone(passenger, PASSENGER, [new URL(passenger.url()).pathname]);

  // The link ends when the passenger stops it, and the page of the family notices by itself
  await passenger.getByRole("button", { name: "Stop sharing" }).click();
  await expect(passenger.getByRole("button", { name: "Make a link" })).toBeVisible();
  await expect(family.getByRole("heading", { name: "This link does not work any more." })).toBeVisible({ timeout: 20_000 });

  query(`
    UPDATE trip_assignments SET status = 'COMPLETED', ended_at = now() WHERE trip_id = '${trip.id}';
    UPDATE trips SET status = 'COMPLETED', actual_completed_at = now() WHERE id = '${trip.id}'`);
  await expect(passenger.getByText("This trip has ended.")).toBeVisible();
});
