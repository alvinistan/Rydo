import { readFileSync } from "node:fs";
import { expect } from "@playwright/test";
import { test } from "./accessible";
import { backendSettings, loginAsAdmin, loginWithSms, query } from "./people";
import { expectToFitAPhone } from "./registration";
import { shot } from "./trip-on-sale";

const ADMIN = "http://localhost:5175";

test("an emergency rings on the admin website and reaches the phones of the team", async ({ page, browser }) => {
  query("DELETE FROM emergency_phones; UPDATE support_tickets SET status = 'CLOSED' WHERE topic = 'EMERGENCY'");
  const digits = `71${String(Date.now()).slice(-7)}`;
  await loginAsAdmin(page);
  await page.goto(`${ADMIN}/help`);
  await expect(page.getByText("No phone yet.")).toBeVisible();
  await page.getByLabel("Whose phone is it?").fill("Night shift");
  await page.getByLabel("Mobile number").fill(`0${digits}`);
  await page.getByRole("button", { name: "Add the phone" }).click();
  await expect(page.getByText(`+94${digits}`)).toBeVisible();
  await page.getByRole("button", { name: "Try the alarm" }).click();
  await expect(page.getByText("You should hear two short tones now.")).toBeVisible();

  const passenger = await (await browser.newContext()).newPage();
  await loginWithSms(passenger, "http://localhost:5173");
  await passenger.goto("http://localhost:5173/help");
  await passenger.getByRole("button", { name: /^Emergency/ }).click();
  await passenger.getByRole("button", { name: "Alert our team without a call" }).click();
  await expect(page.getByRole("alert")).toContainText("Emergency reported on a trip", { timeout: 20_000 });
  await expect(page.getByText("Click anywhere to hear the alarm.")).toHaveCount(0);
  await expect.poll(() => readFileSync(backendSettings.SMS_FILE, "utf8")).toMatch(new RegExp(`\\+94${digits}\\tEmergency \\S+: nobody of the team`));
  await shot(page, "team-alarm");
  await expectToFitAPhone(page, ADMIN, ["/help"]);
  await page.getByRole("button", { name: "I take care of it" }).click();
  await expect(page.getByRole("alert")).toHaveCount(0);
  await page.getByRole("button", { name: "Remove: Night shift" }).click();
  await expect(page.getByText("No phone yet.")).toBeVisible();
});
