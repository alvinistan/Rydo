import { expect } from "@playwright/test";
import { test } from "./accessible";
import { loginAsAdmin, query } from "./people";

const address = "http://localhost:5175/car-sharing/approvals";

test("a visitor cannot see the approvals", async ({ page }) => {
  await page.goto(address);
  await expect(page.getByRole("heading", { name: "Sign in for staff" })).toBeVisible();
});

test.describe("as an admin", () => {
  test.beforeEach(({ page }) => loginAsAdmin(page));

  test("Car Sharing opens only with both approvals, and closes when one ends", async ({ page, request }) => {
    const status = async () => (await request.get("http://localhost:8080/api/v1/car-sharing/status")).json();
    const lastDay = new Date(Date.now() + 86_400_000 * 30).toISOString().slice(0, 10);
    const record = async (kind: string) => {
      await page.getByRole("button", { name: `Record an approval: ${kind}` }).click();
      await page.getByLabel("Approval from").fill("End-to-end test");
      await page.getByLabel("Signed document").fill("Not a real document");
      await page.getByLabel("Valid until, the last day").fill(lastDay);
      await page.getByRole("button", { name: "Save" }).click();
      await expect(page.getByRole("dialog")).toBeHidden();
    };
    const end = async (kind: string) => {
      await page.getByRole("region", { name: kind }).getByRole("button", { name: /^End now/ }).click();
      await page.getByLabel("Reason").fill("End of the test");
      await page.getByRole("dialog").getByRole("button", { name: "End now" }).click();
      await expect(page.getByRole("dialog")).toBeHidden();
    };

    expect(await status()).toEqual({ open: false });
    await page.getByRole("link", { name: "Car Sharing approvals" }).click();
    await record("Legal approval");
    await expect(page.getByText("Record both approvals first")).toBeVisible();
    await record("Insurance approval");
    expect(await status()).toEqual({ open: false });

    await page.getByRole("button", { name: "Open Car Sharing" }).click();
    await expect(page.getByRole("button", { name: "Close Car Sharing" })).toBeVisible();
    expect(await status()).toEqual({ open: true });

    await end("Legal approval");
    await expect(page.getByText("Closed", { exact: true })).toBeVisible();
    expect(await status()).toEqual({ open: false });
    await end("Insurance approval");
    await expect(page.getByRole("heading", { name: "Earlier approvals" })).toBeVisible();
  });

  test("an admin limits the seat price and removes the limit again", async ({ page }) => {
    const limits = () => query("SELECT (business_rule('CS_SEAT_PRICE', NULL, 'CAR_SHARING', now())).value");
    const today = new Intl.DateTimeFormat("sv", { timeZone: "Asia/Colombo" }).format();
    const save = async (highest: string) => {
      await page.getByLabel("Highest price for a seat, LKR").fill(highest);
      await page.getByLabel("Start on").fill(today);
      await page.getByRole("button", { name: "Save changes" }).click();
      await expect(page.getByText("Saved")).toBeVisible();
    };
    await page.goto("http://localhost:5175/business-rules?for=CAR_SHARING");
    expect(limits()).toBe("{}");
    await save("9000");
    expect(limits()).toBe('{"maximum": 9000}');
    await page.reload();
    await save("");
    expect(limits()).toBe("{}");
  });

  test("the pages and the form fit a phone in every language", async ({ page }) => {
    await page.setViewportSize({ width: 360, height: 740 });
    await page.goto(address);
    for (const language of ["ta", "si", "en"]) {
      await page.locator("header select").selectOption(language);
      await page.locator("main section button").first().click();
      await expect(page.getByRole("dialog")).toBeVisible();
      const overflow = await page.evaluate(() =>
        [document.documentElement, document.querySelector("dialog")!].map((part) => part.scrollWidth - part.clientWidth),
      );
      expect(overflow, language).toEqual([0, 0]);
      await page.keyboard.press("Escape");
    }
    await page.goto("http://localhost:5175/business-rules?for=CAR_SHARING");
    await expect(page.locator("main h1")).toBeVisible();
    for (const language of ["ta", "si", "en"]) {
      await page.locator("header select").selectOption(language);
      expect(await page.evaluate(() => document.documentElement.scrollWidth - document.documentElement.clientWidth), language).toBe(0);
    }
  });
});
