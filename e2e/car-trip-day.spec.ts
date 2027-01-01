import { expect } from "@playwright/test";
import { test } from "./accessible";
import { buy, publishTrip } from "./car-trip";
import { loginWithSms, query, release } from "./people";
import { close } from "./ready-car";
import { expectToFitAPhone } from "./registration";

const SITE = "http://localhost:5173";

test.afterEach(close);

test("an owner marks who gets on, starts and finishes the trip", async ({ page: owner, browser }) => {
  test.setTimeout(90_000);
  const { ride, trip } = await publishTrip(owner);
  /** As if time had passed. */
  const departs = (from: string) =>
    query(`ALTER TABLE cs_trips DISABLE TRIGGER USER;
      UPDATE cs_trips SET departs_at = now() + interval '${from}', arrives_at = now() + interval '${from}' + interval '8 hours' WHERE id = '${trip}';
      ALTER TABLE cs_trips ENABLE TRIGGER USER`);
  const first = await (await browser.newContext()).newPage();
  await loginWithSms(first, SITE);
  const booking = await buy(first, trip);
  const second = await (await browser.newContext()).newPage();
  await loginWithSms(second, SITE);
  await buy(second, trip);

  await owner.goto(SITE + ride);
  await expect(owner.getByText("You can start it from", { exact: false })).toBeVisible();
  departs("30 minutes");
  release(trip ?? "", "cs_trip_id");
  await owner.reload();
  await owner.getByRole("button", { name: "Priya Selvan has got on" }).first().click();
  await expect(owner.getByText("On board", { exact: true })).toBeVisible();
  await owner.getByRole("button", { name: "Not on board after all" }).click();
  await expect(owner.getByText("On board", { exact: true })).toHaveCount(0);
  await owner.getByRole("button", { name: "Priya Selvan has got on" }).first().click();
  await expect(owner.getByText("On board", { exact: true })).toBeVisible();
  await owner.getByRole("button", { name: "Start this trip" }).click();
  await owner.getByRole("button", { name: "Yes" }).click();
  await expect(owner.getByText("On the road", { exact: true })).toBeVisible();
  await first.goto(SITE + booking);
  await expect(first.getByRole("link", { name: "Cancel this booking" })).toHaveCount(0);

  departs("-2 hours");
  await expectToFitAPhone(owner, SITE, [ride]);
  await owner.goto(SITE + ride);
  await owner.getByRole("checkbox", { name: "Priya Selvan" }).check();
  await owner.getByRole("button", { name: "Finish this trip" }).click();
  await owner.getByRole("button", { name: "Yes" }).click();
  await expect(owner.getByText("Trip finished")).toBeVisible();
  await expect(owner.getByText("Did not come")).toBeVisible();
  await expect(owner.getByText("Travelled")).toBeVisible();
  await owner.getByRole("link", { name: "Earnings with my car" }).click();
  await expect(owner.getByText("LKR 8,100").first()).toBeVisible();
  await first.context().close();
  await second.context().close();
});
