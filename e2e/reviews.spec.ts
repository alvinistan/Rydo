import { expect } from "@playwright/test";
import { test } from "./accessible";
import { loginAsAdmin, loginWithSms, query } from "./people";
import { expectToFitAPhone } from "./registration";
import { day, putOnSale, shot, tripOnSale } from "./trip-on-sale";

const PASSENGER = "http://localhost:5173";
const ADMIN = "http://localhost:5175";

test("a passenger rates a trip, others read it, and an admin hides it", async ({ browser }) => {
  test.setTimeout(120_000);
  const phone = `+9475${String(Date.now()).slice(-7)}`;
  const start = 310 + (Math.floor(Date.now() / 1000) % 20);
  const trip = tripOnSale(phone, day(start));
  const passenger = await (await browser.newContext()).newPage();
  await passenger.goto(`${PASSENGER}/my-trips`);
  await loginWithSms(passenger);
  await passenger.goto(`${PASSENGER}/trips/${trip.id}`);
  await expect(passenger.getByText(/, new owner$/)).toBeVisible();
  await passenger.goto(`${PASSENGER}/trips/${trip.id}/book?seats=3`);
  await passenger.getByLabel("Full name").fill("Priya Selvan");
  await passenger.getByRole("radio", { name: "Man", exact: true }).check();
  await passenger.getByRole("button", { name: "Continue to payment" }).click();
  await passenger.getByRole("checkbox", { name: "I understand that my van may change" }).check();
  await passenger.getByRole("button", { name: /^Pay/ }).click();
  await passenger.getByRole("button", { name: /works|Pay/ }).first().click();
  await expect(passenger.getByRole("link", { name: "Get help" })).toBeVisible();
  const booking = passenger.url().match(/bookings\/([0-9a-f-]{36})/)?.[1];
  await passenger.goto(`${PASSENGER}/bookings/${booking}/rate`);
  await expect(passenger.getByRole("heading", { name: "You can rate the trip when it is finished." })).toBeVisible();
  // The trip is over
  query(`UPDATE trips SET status = 'IN_PROGRESS', actual_started_at = now() WHERE id = '${trip.id}'`);
  query(`UPDATE bookings SET status = 'COMPLETED' WHERE trip_id = '${trip.id}'`);
  query(`UPDATE trips SET status = 'COMPLETED', actual_completed_at = now() WHERE id = '${trip.id}'`);

  await passenger.goto(`${PASSENGER}/my-trips`);
  await passenger.getByRole("link", { name: "Rate this trip" }).click();
  await expect(passenger.getByRole("button", { name: "Send rating" })).toBeDisabled();
  await passenger.getByRole("radio", { name: "Good", exact: true }).check();
  await passenger.getByRole("checkbox", { name: "Helpful driver" }).check();
  await passenger.getByLabel("Tell others more (optional)").fill("The driver helped with our bags");
  await shot(passenger, "rate-trip");
  await expectToFitAPhone(passenger, PASSENGER, [`/bookings/${booking}/rate`]);
  await passenger.getByRole("radio", { name: "Good", exact: true }).check();
  await passenger.getByRole("checkbox", { name: "Helpful driver" }).check();
  await passenger.getByLabel("Tell others more (optional)").fill("The driver helped with our bags");
  await passenger.getByRole("button", { name: "Send rating" }).click();
  await expect(passenger.getByRole("heading", { name: "Thank you for your rating." })).toBeVisible();
  await passenger.goto(`${PASSENGER}/my-trips`);
  await expect(passenger.getByText("Completed").first()).toBeVisible();
  await expect(passenger.getByRole("link", { name: "Rate this trip" })).toBeHidden();

  const other = putOnSale(phone, day(start + 3), "B");
  const visitor = await (await browser.newContext()).newPage();
  await visitor.goto(`${PASSENGER}/trips/${other}`);
  await visitor.getByRole("link", { name: "Rating 4.0, from 1 trip" }).click();
  // This account has no name of its own
  await expect(visitor.getByText("A passenger")).toBeVisible();
  await expect(visitor.getByText("Selvan")).toBeHidden();
  await expect(visitor.getByText("The driver helped with our bags")).toBeVisible();
  await shot(visitor, "reviews-company");
  await expectToFitAPhone(visitor, PASSENGER, [`/trips/${other}/reviews`, `/trips/${other}`]);

  const admin = await (await browser.newContext()).newPage();
  await loginAsAdmin(admin);
  await admin.goto(`${ADMIN}/reviews`);
  const item = admin.getByRole("listitem").filter({ hasText: query(`SELECT reference FROM bookings WHERE id = '${booking}'`) });
  await shot(admin, "reviews-admin");
  await expect(item.getByRole("button", { name: "Hide" })).toBeDisabled();
  await item.getByLabel("Reason").fill("Names a private person");
  await item.getByRole("button", { name: "Hide" }).click();
  await expect(item).toBeHidden();
  await admin.getByRole("button", { name: "Hidden" }).click();
  await expect(item.getByRole("button", { name: "Show again" })).toBeVisible();
  await expectToFitAPhone(admin, ADMIN, ["/reviews"]);

  await visitor.goto(`${PASSENGER}/trips/${other}`);
  await expect(visitor.getByText(/, new owner$/)).toBeVisible();
});
