import { expect } from "@playwright/test";
import { test } from "./accessible";
import { loginAsAdmin, loginStaff, nextAdminCode, query } from "./people";
import { shot } from "./trip-on-sale";

const ADMIN_SITE = "http://localhost:5175";

test("an admin adds a colleague, who chooses a password, works, and loses the access again", async ({ page, browser }) => {
  const email = `nila-${Date.now()}@example.test`;
  const key = await loginAsAdmin(page);
  await page.getByRole("link", { name: "Staff" }).click();
  await page.getByRole("button", { name: "Add a colleague" }).click();
  await page.getByLabel("Name").fill("Nila Kumar");
  await page.getByLabel("Email").fill(email);
  await page.getByLabel("6-digit code").fill(nextAdminCode(key));
  await page.getByRole("button", { name: "Make the link" }).click();
  const link = (await page.getByTestId("staff-link").textContent()) ?? "";
  expect(link).toMatch(/^http:\/\/localhost:5175\/invitation#[\w-]{43}$/);
  const row = page.getByRole("row", { name: new RegExp(email) });
  await expect(row).toContainText("Invited");
  await shot(page, "staff");

  const other = await browser.newContext({ viewport: { width: 360, height: 740 } });
  const colleague = await other.newPage();
  await colleague.goto(link);
  await colleague.getByLabel("New password").fill("a password for tests");
  await colleague.getByLabel("The same password again").fill("something else");
  await colleague.getByRole("button", { name: "Save" }).click();
  await expect(colleague.getByText("The two passwords are not the same.")).toBeVisible();
  await colleague.getByLabel("The same password again").fill("a password for tests");
  await shot(colleague, "staff-invitation");
  await colleague.getByRole("button", { name: "Save" }).click();
  await expect(colleague.getByText(email)).toBeVisible();
  await colleague.getByRole("link", { name: "Sign in for staff" }).click();
  await loginStaff(colleague, email, "a password for tests");
  await colleague.goto(`${ADMIN_SITE}/staff`);
  await expect(colleague.getByRole("row", { name: /Nila Kumar \(you\)/ })).toBeVisible();

  await page.reload();
  await expect(row).toContainText("Active");
  await row.getByRole("button", { name: "Remove access" }).click();
  await page.getByLabel("6-digit code").fill(nextAdminCode(key));
  await page.locator("form").getByRole("button", { name: "Remove access" }).click();
  await expect(row).toHaveCount(0);
  await colleague.reload();
  await expect(colleague.getByRole("heading", { name: "Sign in for staff" })).toBeVisible();
  expect(query(`SELECT status FROM users WHERE email = '${email}'`)).toBe("CLOSED");

  await colleague.goto(link);
  await colleague.getByLabel("New password").fill("a password for tests");
  await colleague.getByLabel("The same password again").fill("a password for tests");
  await colleague.getByRole("button", { name: "Save" }).click();
  await expect(colleague.getByText(/used already or is too old/)).toBeVisible();
  await other.close();
});
