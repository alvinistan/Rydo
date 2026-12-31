import { expect, type Page } from "@playwright/test";
import { test } from "./accessible";
import { loginWithSms, query } from "./people";
import { readyCompany } from "./ready-company";

const OWNER = "http://localhost:5174";

/** A day from now, as in Sri Lanka. */
const day = (days: number) => new Intl.DateTimeFormat("en-CA", { timeZone: "Asia/Colombo" }).format(Date.now() + days * 86_400_000);

async function choose(page: Page, label: string, words: string, name = words) {
  await page.getByRole("combobox", { name: label, exact: true }).click();
  await page.getByRole("combobox", { name: label, exact: true }).fill(words);
  await page.getByRole("option", { name }).first().click();
}

test("a company writes a return trip, sells it, changes it and cancels it", async ({ page }) => {
  test.setTimeout(90_000);
  const { plate, driver } = readyCompany(await loginWithSms(page, OWNER));
  await page.goto(OWNER);
  await page.getByRole("link", { name: "Returning empty?" }).click();

  // Nothing is sent while something is missing
  await page.getByRole("button", { name: "Publish trip" }).click();
  await expect(page.getByText("Something is still missing.", { exact: false })).toBeVisible();

  await choose(page, "From", "colo", "Colombo");
  await choose(page, "To", "யாழ்", "Jaffna");
  await page.getByLabel("Date", { exact: true }).fill(day(3));
  await page.getByLabel("Leaves at").fill("20:00");
  await expect(page.getByText(/^Arrives about .* km by road/)).toBeVisible();
  await page.getByLabel("Arrives at").fill("04:30");
  await page.getByLabel("Price for a seat, LKR").fill("4,500");
  await page.getByLabel("Price for the full van, LKR").fill("38,000");
  await page.getByRole("radio", { name: plate }).check();
  await expect(page.getByLabel("Driver", { exact: true })).toHaveValue(/.+/);
  await expect(page.getByText("LKR 40,500")).toBeVisible();
  await expect(page.getByText("LKR 36,450")).toBeVisible();

  // An own stop and one more pickup
  await page.getByRole("button", { name: "Edit stops" }).click();
  await page.getByLabel("Name of the stop").fill("Test office");
  await choose(page, "Town", "kurunegala", "Kurunegala");
  await page.getByRole("button", { name: "Save stop" }).click();
  await expect(page.getByText("Saved. You can choose it as a place now.")).toBeVisible();
  await page.getByRole("button", { name: "Add a pickup" }).click();
  const stop = page.getByRole("group", { name: "Pickup 3" });
  await stop.getByRole("combobox", { name: "Place" }).click();
  await stop.getByRole("combobox", { name: "Place" }).fill("test off");
  await stop.getByRole("option", { name: "Test office" }).click();
  await stop.getByLabel("Time", { exact: true }).fill("22:00");
  if (process.env.SHOTS) await page.screenshot({ path: `${process.env.SHOTS}/new-trip.png`, fullPage: true });

  await page.getByRole("button", { name: "Publish trip" }).click();
  await expect(page.getByRole("heading", { level: 1, name: "Colombo → Jaffna" })).toBeVisible();
  await expect(page.getByText("Both sections")).toBeVisible();
  await expect(page.getByRole("listitem").filter({ hasText: "Test office" })).toBeVisible();
  const id = new URL(page.url()).pathname.split("/").pop();
  expect(query(`SELECT status || count(s.*) FROM trips t JOIN trip_seats s ON s.trip_id = t.id WHERE t.id = '${id}' GROUP BY status`)).toBe("PUBLISHED9");
  expect(query(`SELECT count(*) FROM occupancies WHERE period && (SELECT occupied FROM trips WHERE id = '${id}') AND resource_id IN (SELECT vehicle_id FROM trips WHERE id = '${id}')`)).toBe("1");
  if (process.env.SHOTS) await page.screenshot({ path: `${process.env.SHOTS}/trip.png`, fullPage: true });

  // The van cannot leave again while it is away
  await page.getByRole("link", { name: "Return trips" }).click();
  await choose(page, "From", "jaffna", "Jaffna");
  await choose(page, "To", "colombo", "Colombo");
  await page.getByLabel("Date", { exact: true }).fill(day(4));
  await page.getByLabel("Leaves at").fill("03:00");
  await expect(page.getByText("Has another trip at that time").first()).toBeVisible();

  // The schedule and the dashboard show it
  await page.getByRole("link", { name: "Trip schedules" }).click();
  await expect(page.getByRole("row", { name: plate })).toContainText("8:00");
  await expect(page.getByRole("row", { name: plate })).toContainText(driver);
  if (process.env.SHOTS) await page.screenshot({ path: `${process.env.SHOTS}/schedule.png`, fullPage: true });
  await page.goto(OWNER);
  await expect(page.getByRole("table")).toContainText("Colombo → Jaffna");

  // Every page fits a phone in every language
  await page.setViewportSize({ width: 360, height: 740 });
  for (const path of ["/", "/trips", `/trips/${id}`, "/schedules", "/new-return-trip"]) {
    await page.goto(`${OWNER}${path}`);
    await expect(page.locator("main h1")).toBeVisible();
    await expect(page.getByText("Loading")).toHaveCount(0);
    for (const language of ["ta", "si", "en"]) {
      await page.locator("header select").selectOption(language);
      const overflow = await page.evaluate(() => document.documentElement.scrollWidth - document.documentElement.clientWidth);
      expect(overflow, `${path} ${language}`).toBe(0);
    }
  }
  await page.setViewportSize({ width: 1280, height: 900 });

  // Off sale, a new price, on sale again, and cancelled with a reason
  await page.goto(`${OWNER}/trips/${id}`);
  await page.getByRole("button", { name: "Take off sale and change" }).click();
  await page.getByRole("button", { name: "Continue and publish" }).click();
  await expect(page.getByLabel("Arrives at")).toHaveValue("04:30");
  await page.getByLabel("Price for a seat, LKR").fill("4800");
  await page.getByRole("button", { name: "Publish trip" }).click();
  await expect(page.getByText("LKR 4,800")).toBeVisible();
  await page.getByRole("button", { name: "Cancel trip" }).click();
  await page.getByLabel("Reason").fill("Engine");
  await page.getByRole("button", { name: "Cancel trip" }).click();
  await expect(page.getByText("Cancelled", { exact: true })).toBeVisible();
  await page.getByRole("link", { name: "Trips", exact: true }).click();
  await expect(page.getByText("No trips here.")).toBeVisible();
  await page.getByRole("button", { name: "Cancelled" }).click();
  await expect(page.getByRole("table")).toContainText("Colombo → Jaffna");
});
