import { expect } from "@playwright/test";
import { test } from "./accessible";
import { loginAsAdmin, query } from "./people";
import { day, shot, tripOnSale } from "./trip-on-sale";

test("an admin gives one company its own commission and ends it again", async ({ page }) => {
  const phone = `+9478${String(Date.now()).slice(-7)}`;
  tripOnSale(phone, day(240));
  const id = query(`SELECT o.id FROM owners o JOIN users u ON u.id = o.user_id WHERE u.phone = '${phone}'`);
  const name = `Own Rules ${phone.slice(-5)}`;
  query(`UPDATE owners SET display_name = '${name}' WHERE id = '${id}'`);
  const commission = (owner: string) => query(`SELECT (business_rule('COMMISSION', ${owner}, 'RETURN_TRIP', now())).value->>'percent'`);

  await loginAsAdmin(page);
  await page.goto("http://localhost:5175/business-rules");
  await page.getByLabel("Company", { exact: true }).selectOption({ label: name });
  await expect(page.getByRole("heading", { name: `Business rules for ${name}` })).toBeVisible();
  await page.getByLabel("Commission, percent").fill("7");
  await page.getByLabel("Start on").fill(day(0));
  await shot(page, "company-rules");
  await page.getByRole("button", { name: "Save changes" }).click();
  await expect(page.getByText("Saved")).toBeVisible();
  expect(commission(`'${id}'`)).toBe("7");
  expect(commission("NULL")).toBe("10");

  await page.getByRole("link", { name: "See all earlier and planned rules" }).click();
  await expect(page.getByRole("row", { name: new RegExp(name) })).toHaveCount(1);
  await shot(page, "company-rules-history");
  await page.getByRole("button", { name: /^End now/ }).click();
  await expect(page.getByRole("button", { name: /^End now/ })).toHaveCount(0);
  expect(commission(`'${id}'`)).toBe("10");
  await page.setViewportSize({ width: 360, height: 740 });
  await page.goto(`http://localhost:5175/business-rules?company=${id}`);
  await expect(page.getByLabel("Commission, percent")).toHaveValue("10");
  for (const language of ["ta", "si", "en"]) {
    await page.locator("header select").selectOption(language);
    expect(await page.evaluate(() => document.documentElement.scrollWidth - document.documentElement.clientWidth), language).toBe(0);
  }
});
