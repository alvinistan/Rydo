import { expect } from "@playwright/test";
import { test } from "./accessible";
import { loginAsAdmin } from "./people";

const address = "http://localhost:5175/vehicle-catalogue";

test("the catalogue is closed to visitors", async ({ page }) => {
  await page.goto(address);
  await expect(page.getByRole("heading", { name: "Sign in for staff" })).toBeVisible();
});

test.describe("as an admin", () => {
  test.beforeEach(({ page }) => loginAsAdmin(page));

  test("records a seat number with its source, and takes it back", async ({ page, request }) => {
    const variants = async () => (await request.get("http://localhost:8080/api/v1/vehicle-catalogue/variants?q=kdh222")).json();
    await page.goto("http://localhost:5175");
    await page.getByRole("link", { name: "Vehicle catalogue" }).click();
    await page.getByLabel("Search brand, model or code").fill("kdh222");
    const row = page.getByRole("row", { name: /KDH222/ });
    await expect(row).toContainText("Unknown");

    await row.getByRole("button", { name: /^Edit/ }).click();
    const status = page.getByLabel("What is known about the seats");
    await status.selectOption("REFERENCE_ONLY");
    await page.getByLabel("Passenger seats, without the driver").fill("9");
    await page.getByRole("button", { name: "Save" }).click();
    await expect(page.getByText("Say where the seat number")).toBeVisible();
    await page.getByLabel("Source").fill("End-to-end test");
    await page.getByRole("button", { name: "Save" }).click();
    await expect(row).toContainText("9, for reference");
    expect((await variants())[0].referencePassengerSeats).toBe(9);

    await row.getByRole("button", { name: /^Edit/ }).click();
    await status.selectOption("UNKNOWN");
    await page.getByLabel("Source").fill("");
    await page.getByRole("button", { name: "Save" }).click();
    await expect(row).toContainText("Unknown");
    expect((await variants())[0].referencePassengerSeats).toBeUndefined();
  });

  test("all parts fit a phone in every language", async ({ page }) => {
    await page.setViewportSize({ width: 360, height: 740 });
    for (const part of ["models", "brands", "categories", "features"]) {
      await page.goto(`${address}?part=${part}`);
      for (const language of ["ta", "si", "en"]) {
        await page.locator("header select").selectOption(language);
        await expect(page.getByRole("table").first()).toBeVisible();
        const overflow = await page.evaluate(() => document.documentElement.scrollWidth - document.documentElement.clientWidth);
        expect(overflow, `${part} ${language}`).toBe(0);
      }
    }
  });
});
