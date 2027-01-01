import { readFileSync } from "node:fs";
import { expect } from "@playwright/test";
import { test } from "./accessible";
import { loginAsAdmin, query } from "./people";
import { expectToFitAPhone } from "./registration";
import { shot, tripOnSale, day } from "./trip-on-sale";

const ADMIN = "http://localhost:5175";

test("an admin finds who changed what and why", async ({ page }) => {
  const trip = tripOnSale(`+9477${String(Date.now()).slice(-7)}`, day(285 + (Math.floor(Date.now() / 1000) % 20)));
  const plate = query(`SELECT v.registration_number FROM vehicles v JOIN trips t ON t.vehicle_id = v.id WHERE t.id = '${trip.id}'`);
  await loginAsAdmin(page);
  await page.goto(`${ADMIN}/vehicles/${query(`SELECT vehicle_id FROM trips WHERE id = '${trip.id}'`)}`);
  await expect(page.getByText(plate).first()).toBeVisible();
  // Older entries than one page holds
  query(`INSERT INTO audit_logs (action, entity_type, before_state, after_state) SELECT 'UPDATE', 'ROUTE', '{"minutes": 475}', '{"minutes": 480, "reason": "Measured"}' FROM generate_series(1, 120)`);

  await page.getByRole("link", { name: "Audit log" }).click();
  await expect(page.getByRole("row")).toHaveCount(51);
  await expect(page.getByRole("cell", { name: "Measured" }).first()).toBeVisible();
  await page.getByRole("button", { name: "Show older ones" }).click();
  await expect(page.getByRole("row")).toHaveCount(101);
  await page.getByText("Details").first().click();
  await expect(page.getByText("Before: 475").first()).toBeVisible();
  await shot(page, "audit-log");
  await expectToFitAPhone(page, ADMIN, ["/audit-log"]);

  await page.getByLabel("Search a person, booking or vehicle").fill(plate);
  const row = page.getByRole("row", { name: new RegExp(`${plate}.*Personal details opened`) });
  await expect(row.first()).toBeVisible();
  await expect(page.getByText("Measured")).toHaveCount(0);
  const [file] = await Promise.all([page.waitForEvent("download"), page.getByRole("button", { name: "Download" }).click()]);
  expect(readFileSync(await file.path(), "utf8")).toContain(plate);
  await page.getByLabel("Action").selectOption({ label: "Money" });
  await expect(page.getByText("Nothing fits this search.")).toBeVisible();
});
