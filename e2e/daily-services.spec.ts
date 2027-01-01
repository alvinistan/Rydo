import { expect, type Page } from "@playwright/test";
import { test } from "./accessible";
import { loginWithSms, query } from "./people";
import { readyCompany } from "./ready-company";

const OWNER = "http://localhost:5174";
const day = (days: number) => new Intl.DateTimeFormat("en-CA", { timeZone: "Asia/Colombo" }).format(Date.now() + days * 86_400_000);

async function choose(page: Page, label: string, words: string, name: string) {
  await page.getByRole("combobox", { name: label, exact: true }).click();
  await page.getByRole("combobox", { name: label, exact: true }).fill(words);
  await page.getByRole("option", { name }).first().click();
}

test("a company starts a daily service, changes it and pauses it", async ({ page }) => {
  test.setTimeout(90_000);
  const { plate, driver } = readyCompany(await loginWithSms(page, OWNER));
  await page.goto(`${OWNER}/daily-services`);
  await expect(page.getByText("You have no daily service yet.", { exact: false })).toBeVisible();
  await page.getByRole("button", { name: "Add a daily service" }).click();
  await page.getByRole("button", { name: "Start the service" }).click();
  await expect(page.getByText("Something is still missing.", { exact: false })).toBeVisible();

  await choose(page, "From", "jaffna", "Jaffna");
  await choose(page, "To", "colombo", "Colombo");
  await expect(page.getByText("Runs on: Every day")).toBeVisible();
  await page.getByLabel("First day").fill(day(1));
  await page.getByLabel("Leaves at").fill("23:00");
  await expect(page.getByText(/^Arrives about .* km by road/)).toBeVisible();
  await page.getByLabel("Price for a seat, LKR").fill("3,800");
  await page.getByLabel("Usual vehicle").selectOption({ label: `${plate}, Driver: ${driver}` });
  await page.getByRole("button", { name: "Start the service" }).click();

  // Every coming day has its own trip and its own seats
  await expect(page.getByRole("heading", { name: "Jaffna to Colombo, 23:00" })).toBeVisible();
  await expect(page.getByText("Running", { exact: true })).toBeVisible();
  const rows = page.getByRole("table").getByRole("row");
  await expect(rows).toHaveCount(8);
  await expect(rows.nth(1)).toContainText("0 of 9");
  await expect(rows.nth(1)).toContainText("Open");
  await page.getByRole("button", { name: "All 30 days" }).click();
  await expect(rows).toHaveCount(31);
  await page.getByRole("button", { name: "Fewer days" }).click();
  const count = (where: string) => query(`SELECT count(*) FROM trips t JOIN vehicles v ON v.id = t.vehicle_id WHERE v.registration_number = '${plate}' AND ${where}`);
  expect(count("t.status = 'PUBLISHED' AND t.seat_price = 3800")).toBe("30");
  if (process.env.SHOTS) await page.screenshot({ path: `${process.env.SHOTS}/daily.png`, fullPage: true });

  // One weekday less and a new price
  await page.getByRole("button", { name: "Mon", exact: true }).click();
  await expect(page.getByText("Runs on: 6 days a week")).toBeVisible();
  await page.getByLabel("Price for a seat, LKR").fill("4000");
  await page.getByRole("button", { name: "Save changes" }).click();
  await expect(page.getByText("Saved. The next days follow the new plan.")).toBeVisible();
  expect(count("t.status = 'PUBLISHED' AND t.seat_price <> 4000")).toBe("0");
  expect(count("t.status = 'PUBLISHED' AND extract(isodow FROM t.service_date) = 1")).toBe("0");
  await expect(page.getByRole("table")).not.toContainText("Mon");

  // The page fits a phone in every language
  await page.setViewportSize({ width: 360, height: 740 });
  for (const language of ["ta", "si", "en"]) {
    await page.locator("header select").selectOption(language);
    expect(await page.evaluate(() => document.documentElement.scrollWidth - document.documentElement.clientWidth), language).toBe(0);
  }
  await page.setViewportSize({ width: 1280, height: 900 });

  await page.getByRole("button", { name: "Pause the service" }).click();
  await expect(page.getByText("No days on sale.")).toBeVisible();
  expect(count("t.status = 'PUBLISHED'")).toBe("0");
  await page.getByRole("button", { name: "Start again" }).click();
  await expect(rows).toHaveCount(8);

  // A day opens like every other trip
  await rows.nth(1).getByRole("link").click();
  await expect(page.getByRole("heading", { level: 1, name: "Jaffna → Colombo" })).toBeVisible();
  await expect(page.getByText(driver)).toBeVisible();
});
