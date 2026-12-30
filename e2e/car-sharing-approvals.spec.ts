import { expect, test } from "@playwright/test";
import { adminHeaders } from "./admin";

const address = "http://localhost:5175/car-sharing/approvals";

test("a visitor cannot see the approvals", async ({ page }) => {
  await page.goto(address);
  await expect(page.getByRole("heading", { name: "Only for admins" })).toBeVisible();
});

test.describe("as an admin", () => {
  test.beforeEach(async ({ context }) => context.setExtraHTTPHeaders(adminHeaders()));

  test("a price opens only with both approvals, and closes when one ends", async ({ page, request }) => {
    const status = async () => (await request.get("http://localhost:8080/api/v1/car-sharing/status")).json();
    const lastDay = new Date(Date.now() + 86_400_000 * 30).toISOString().slice(0, 10);
    const record = async (kind: string) => {
      await page.getByRole("button", { name: `Record an approval: Share the travel cost, ${kind}` }).click();
      await page.getByLabel("Approval from").fill("End-to-end test");
      await page.getByLabel("Signed document").fill("Not a real document");
      await page.getByLabel("Valid until, the last day").fill(lastDay);
      await page.getByRole("button", { name: "Save" }).click();
      await expect(page.getByRole("dialog")).toBeHidden();
    };
    const end = async (kind: string) => {
      await page.getByRole("region", { name: `Share the travel cost, ${kind}` }).getByRole("button", { name: /^End now/ }).click();
      await page.getByLabel("Reason").fill("End of the test");
      await page.getByRole("dialog").getByRole("button", { name: "End now" }).click();
      await expect(page.getByRole("dialog")).toBeHidden();
    };

    expect(await status()).toEqual({ open: false, pricingMethods: [] });
    await page.goto("http://localhost:5175");
    await page.getByRole("link", { name: "Car Sharing approvals" }).click();
    await expect(page.getByText("Switched off")).toHaveCount(2);

    await record("Legal approval");
    await expect(page.getByText("Switched off")).toHaveCount(2);
    expect((await status()).open).toBe(false);

    await record("Insurance approval");
    await expect(page.getByText("Both approvals valid")).toBeVisible();
    expect(await status()).toEqual({ open: true, pricingMethods: ["COST_SHARING"] });

    await end("Legal approval");
    await expect(page.getByText("Switched off")).toHaveCount(2);
    expect((await status()).open).toBe(false);
    await end("Insurance approval");
    await expect(page.getByRole("heading", { name: "Earlier approvals" })).toBeVisible();
  });

  test("the page and its form fit a phone in every language", async ({ page }) => {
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
  });
});
