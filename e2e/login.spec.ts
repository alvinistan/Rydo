import { expect } from "@playwright/test";
import { test } from "./accessible";
import { loginAsAdmin, loginWithSms, query } from "./people";

for (const [name, address] of [["passengers", "http://localhost:5173"], ["companies", "http://localhost:5174"]] as const) {
  test(`${name} log in by SMS, stay logged in and sign out`, async ({ page, context }) => {
    const phone = await loginWithSms(page, address);
    await page.reload();
    await page.getByRole("link", { name: "My account" }).click();
    await expect(page.getByText(phone)).toBeVisible();
    await page.getByLabel("Your name").fill("Test Person");
    await page.getByRole("button", { name: "Save", exact: true }).click();
    await expect(page.getByText("Saved")).toBeVisible();
    await page.reload();
    await expect(page.getByLabel("Your name")).toHaveValue("Test Person");

    const [cookie] = await context.cookies("https://localhost/api/v1/auth");
    expect(cookie).toMatchObject({ httpOnly: true, secure: true, sameSite: "Strict" });
    expect(await page.evaluate(() => JSON.stringify([localStorage, sessionStorage]))).not.toContain("ey");

    await page.getByRole("button", { name: "Sign out" }).click();
    await expect(page.getByRole("link", { name: "Sign in or register" })).toBeVisible();
    await page.reload();
    await expect(page.getByRole("link", { name: "Sign in or register" })).toBeVisible();
  });
}

test("an admin plans a new commission and takes the plan back", async ({ page }) => {
  await loginAsAdmin(page);
  await page.getByRole("link", { name: "Business rules" }).click();
  const plans = "SELECT count(*) FROM business_rules WHERE lower(effective) > now()";
  const before = query(plans);
  await page.getByLabel("Commission, percent").fill("12.5");
  await page.getByLabel("Start on").fill("2035-01-11");
  await page.getByRole("button", { name: "Save changes" }).click();
  await expect(page.getByText("Saved")).toBeVisible();
  expect(query("SELECT (business_rule('COMMISSION', NULL, NULL, '2035-01-11 00:00+05:30')).value->>'percent'")).toBe("12.5");
  expect(query("SELECT (business_rule('COMMISSION', NULL, NULL, '2035-01-10 23:59+05:30')).value->>'percent'")).toBe("10");

  await page.getByRole("link", { name: "See all earlier and planned rules" }).click();
  await page.getByRole("row", { name: /12.5%.*2035/ }).getByRole("button").click();
  await expect(page.getByText("12.5%")).toHaveCount(0);
  expect(query(plans)).toBe(before);
});

test("login and rules fit a phone in every language", async ({ page }) => {
  await page.setViewportSize({ width: 360, height: 740 });
  const check = async () => {
    for (const language of ["ta", "si", "en"]) {
      await page.locator("header select").selectOption(language);
      const overflow = await page.evaluate(() => document.documentElement.scrollWidth - document.documentElement.clientWidth);
      expect(overflow, `${page.url()} ${language}`).toBe(0);
    }
  };
  await page.goto("http://localhost:5173/login");
  await check();
  await loginAsAdmin(page);
  for (const path of ["/business-rules", "/business-rules/history", "/account"]) {
    await page.goto(`http://localhost:5175${path}`);
    await expect(page.locator("main h1")).toBeVisible();
    await check();
  }
});
