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

test("a passenger of a shared car raises an emergency, and reports and blocks the owner", async ({ page: owner, browser }) => {
  test.setTimeout(150_000);
  const { ride, trip } = await publishTrip(owner);
  const passenger = await (await browser.newContext()).newPage();
  const phone = await loginWithSms(passenger, SITE);
  query(`UPDATE users SET full_name = 'Priya Safe' WHERE phone = '${phone}'`);
  const booking = await buy(passenger, trip);

  await passenger.getByRole("link", { name: "Safety" }).click();
  await expect(passenger.getByText("Nobody yet. Add somebody you trust.")).toBeVisible();
  await passenger.getByLabel("Mobile number").fill("077 111 2233");
  await passenger.getByRole("button", { name: "Save" }).click();
  await expect(passenger.getByText("Saved", { exact: true })).toBeVisible();
  await passenger.getByRole("button", { name: /^Emergency/ }).click();
  await shot(passenger, "car-safety-passenger");
  await passenger.getByRole("button", { name: "Alert our team without a call" }).click();
  await expect(passenger.getByText("Our team has your alert.")).toBeVisible();

  const admin = await (await browser.newContext()).newPage();
  await loginAsAdmin(admin);
  await admin.goto(`${ADMIN}/help`);
  await admin.getByRole("link", { name: /Emergency.*Shared car.*Priya Safe/s }).first().click();
  await expect(admin.getByRole("link", { name: /^Call the owner, \+94/ })).toBeVisible();
  query(`ALTER TABLE cs_trips DISABLE TRIGGER USER; UPDATE cs_trips SET status = 'IN_PROGRESS', started_at = now() - interval '1 hour' WHERE id = '${trip}'; ALTER TABLE cs_trips ENABLE TRIGGER USER;
    INSERT INTO cs_locations (trip_id, recorded_at, geo, accuracy_m) VALUES ('${trip}', clock_timestamp(), ST_MakePoint(80.1, 7.5)::geography, 8)`);
  await admin.getByRole("button", { name: "Show where the car is" }).click();
  await expect(admin.getByRole("link", { name: /7\.50000, 80\.10000/ })).toBeVisible();
  await shot(admin, "car-safety-admin");
  await admin.getByLabel("What was done? Only the team sees it.").fill("Called, all is well.");
  await admin.getByRole("button", { name: "Close", exact: true }).click();
  await expect(admin.getByText("Closed", { exact: true })).toBeVisible();

  await passenger.goto(`${SITE}${booking}/safety`);
  await passenger.getByRole("link", { name: "Report or block" }).click();
  await passenger.getByRole("radio", { name: "Asked for more money" }).check();
  await passenger.getByLabel("Add something, if you can").fill("LKR 500 more at the end");
  await shot(passenger, "car-safety-report");
  await passenger.getByRole("button", { name: "Send report" }).click();
  await passenger.waitForURL(/\/help\/[0-9a-f-]{36}$/);
  await expect(passenger.getByRole("heading", { name: "Asked for more money" })).toBeVisible();
  await admin.goto(`${ADMIN}/help`);
  await admin.getByRole("link", { name: /LKR 500 more at the end/ }).first().click();
  await expect(admin.getByText("Reports about this person")).toBeVisible();
  const report = new URL(admin.url()).pathname;
  await expectToFitAPhone(admin, ADMIN, [new URL(admin.url()).pathname]);
  await admin.getByRole("link", { name: "Look at the car owner or suspend" }).click();
  await expect(admin.getByRole("radio", { name: "Suspend" })).toBeVisible();

  // The overview of Car Sharing, a warning, and money back from the next payout of the owner
  await admin.goto(`${ADMIN}/car-sharing/today`);
  await expect(admin.getByRole("link", { name: /LKR 500 more at the end/ }).first()).toBeVisible();
  await expect(admin.getByRole("heading", { name: "Trips on the road" })).toBeVisible();
  await shot(admin, "car-today");
  await admin.goto(`${ADMIN}/car-sharing/reported-people`);
  const card = admin.getByRole("listitem").filter({ has: admin.locator(`a[href="${report}"]`) });
  await card.getByRole("button", { name: /^Warn/ }).click();
  await card.getByLabel("What should this person read? Do not name who reported them.").fill("Ask only for the agreed price");
  await card.getByRole("button", { name: "Send warning" }).click();
  await expect(card.getByText("Warnings: 1", { exact: false })).toBeVisible();
  await shot(admin, "car-reported");
  query(`ALTER TABLE cs_trips DISABLE TRIGGER USER; ALTER TABLE cs_bookings DISABLE TRIGGER USER;
    UPDATE cs_trips SET status = 'COMPLETED', completed_at = now() WHERE id = '${trip}'; UPDATE cs_bookings SET status = 'COMPLETED' WHERE trip_id = '${trip}' AND status = 'CONFIRMED';
    ALTER TABLE cs_trips ENABLE TRIGGER USER; ALTER TABLE cs_bookings ENABLE TRIGGER USER`);
  await admin.goto(ADMIN + report);
  await admin.getByLabel("How much goes back?").fill("500");
  await admin.getByLabel("Who pays for it?").selectOption({ label: "The car owner, from the next payout" });
  await shot(admin, "car-complaint");
  await admin.getByRole("button", { name: "Refund and close" }).click();
  await expect(admin.getByText("The car owner pays", { exact: false })).toBeVisible();
  await expectToFitAPhone(admin, ADMIN, ["/car-sharing/today", "/car-sharing/reported-people", report]);

  await passenger.goto(`${SITE}${booking}/safety`);
  await expectToFitAPhone(passenger, SITE, [`${booking}/safety`, `${booking}/report`]);
  await passenger.goto(`${SITE}${booking}/safety`);
  await passenger.getByRole("button", { name: /^Allow again/ }).click();
  await expect(passenger.getByText("People you blocked")).toBeHidden();

  // The owner about the passenger
  await owner.goto(SITE + ride);
  await owner.getByRole("link", { name: /^Report or block/ }).first().click();
  await expect(owner.getByRole("radio")).toHaveCount(2);
  await owner.getByRole("button", { name: "Only block" }).click();
  await expect(owner.getByText("People you blocked")).toBeVisible();
  await expect(owner.getByRole("button", { name: /^Emergency/ })).toBeVisible();
  await passenger.context().close();
  await admin.context().close();
});
