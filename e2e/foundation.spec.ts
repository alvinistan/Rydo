import { expect, test } from "@playwright/test";

const apps = [
  { name: "Passenger", url: "http://localhost:5173" },
  { name: "Owner", url: "http://localhost:5174" },
  { name: "Admin", url: "http://localhost:5175" },
];

const languages = [
  { code: "en", connected: "Connected", font: "Inter Variable" },
  { code: "ta", connected: "இணைக்கப்பட்டுள்ளது", font: "Noto Sans Tamil Variable" },
  { code: "si", connected: "සම්බන්ධයි", font: "Noto Sans Sinhala Variable" },
];

for (const app of apps) {
  test(`${app.name}: reaches the backend and shows the configured brand`, async ({ page }) => {
    await page.goto(app.url);
    await expect(page.getByRole("status")).toHaveText("Connected");
    await expect(page.getByTestId("brand")).toHaveText("வேன் Test Brand");
    await expect(page).toHaveTitle(`வேன் Test Brand · ${app.name}`);
  });

  test(`${app.name}: all languages use their own font and fit a phone`, async ({ page }) => {
    await page.setViewportSize({ width: 360, height: 740 });
    await page.goto(app.url);
    for (const { code, connected, font } of languages) {
      await page.locator("select").selectOption(code);
      await expect(page.getByRole("status")).toHaveText(connected);
      await expect(page.locator("html")).toHaveAttribute("lang", code);
      const loaded = await page.evaluate(async () => {
        await document.fonts.ready;
        return [...document.fonts].filter((f) => f.status === "loaded").map((f) => f.family.replaceAll('"', ""));
      });
      expect(loaded).toContain(font);
      const overflow = await page.evaluate(() => document.documentElement.scrollWidth - document.documentElement.clientWidth);
      expect(overflow).toBe(0);
    }
    await page.reload();
    await expect(page.locator("html")).toHaveAttribute("lang", "si");
  });
}

test("a direct link to an unknown page offers a way back", async ({ page }) => {
  await page.goto("http://localhost:5173/nowhere");
  await page.getByRole("link", { name: "Go to the home page" }).click();
  await expect(page.getByRole("status")).toHaveText("Connected");
});

test("an unreachable backend is reported and can be retried", async ({ page }) => {
  await page.route("**/actuator/**", (route) => route.abort());
  await page.goto("http://localhost:5173");
  await expect(page.getByRole("status")).toContainText("Cannot reach the service");
  await page.unroute("**/actuator/**");
  await page.getByRole("button", { name: "Try again" }).click();
  await expect(page.getByRole("status")).toHaveText("Connected");
});
