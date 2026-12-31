import { expect } from "@playwright/test";
import { test } from "./accessible";
import { loginAsAdmin } from "./people";

const ADMIN = "http://localhost:5175";

test("an admin adds a place, checks a position and sets a route", async ({ page }) => {
  const name = `Test Junction ${Date.now()}`;
  await loginAsAdmin(page);
  await page.goto(`${ADMIN}/places`);
  await page.getByRole("button", { name: "Add a place" }).click();
  const dialog = page.getByRole("dialog");
  await dialog.getByLabel("Kind of place").selectOption("Landmark");
  await dialog.getByLabel("Belongs to").selectOption({ label: "Kilinochchi" });
  await dialog.getByLabel("Name", { exact: true }).fill(name);
  await dialog.getByLabel("Position on the map").fill("London");
  await dialog.getByRole("button", { name: "Save" }).click();
  await expect(dialog.getByText("Enter a position in Sri Lanka")).toBeVisible();
  await dialog.getByLabel("Position on the map").fill("9.39, 80.40");
  await dialog.getByRole("button", { name: "Save" }).click();
  await expect(page.getByText("Saved", { exact: true })).toBeVisible();

  await page.getByLabel("Search by name, area or company").fill(name);
  await expect(page.getByText("9.3900, 80.4000")).toBeVisible();
  await page.getByRole("button", { name: `Edit: ${name}` }).click();
  await dialog.getByLabel("In use").uncheck();
  await dialog.getByRole("button", { name: "Save" }).click();
  await expect(page.getByRole("row", { name: new RegExp(name) }).getByText("Switched off")).toBeVisible();

  const form = page.getByRole("form", { name: "Set the values for a route" });
  await form.getByLabel("From").selectOption("Colombo");
  await form.getByLabel("To").selectOption("Jaffna");
  await form.getByLabel("Kilometres").fill("396");
  await form.getByLabel("Hours").fill("8");
  await form.getByRole("button", { name: "Save" }).click();
  await expect(page.getByRole("row", { name: /Colombo Jaffna 396 km 8 h 0 min/ })).toBeVisible();
});
