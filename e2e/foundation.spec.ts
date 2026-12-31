import { expect, type Page } from "@playwright/test";
import { test } from "./accessible";
import { loginAsAdmin } from "./people";

const apps = [
  { name: "Passenger", url: "http://localhost:5173" },
  { name: "Owner", url: "http://localhost:5174" },
  { name: "Admin", url: "http://localhost:5175" },
];

const languages = [
  { code: "en", connected: "Connected", dashboard: "Dashboard", font: "Inter Variable" },
  { code: "ta", connected: "இணைக்கப்பட்டுள்ளது", dashboard: "முகப்பு", font: "Noto Sans Tamil Variable" },
  { code: "si", connected: "සම්බන්ධයි", dashboard: "පුවරුව", font: "Noto Sans Sinhala Variable" },
] as const;

/** The admin website shows its home page only to staff. */
async function open(page: Page, app: (typeof apps)[number]) {
  if (app.name === "Admin") await loginAsAdmin(page);
  else await page.goto(app.url);
}

const titles = { en: "Going home? Share the van.", ta: "ஊருக்குப் போகிறீர்களா? வேனைப் பகிருங்கள்.", si: "ගෙදර යනවාද? වෑන් රථය බෙදාගන්න." };

/** Words that the page shows in its language. The home page of the passengers has no line about the connection. */
const answered = (page: Page, app: (typeof apps)[number], words: (typeof languages)[number]) =>
  app.name !== "Owner"
    ? expect(page.getByRole("heading", { level: 1 })).toHaveText(app.name === "Admin" ? words.dashboard : titles[words.code])
    : expect(page.getByRole("status")).toHaveText(words.connected);

for (const app of apps) {
  test(`${app.name}: reaches the backend and shows the configured brand`, async ({ page }) => {
    await open(page, app);
    await answered(page, app, languages[0]);
    await expect(page.getByTestId("brand")).toHaveText("வேன் Test Brand");
    await expect(page).toHaveTitle(`வேன் Test Brand · ${app.name}`);
  });

  test(`${app.name}: all languages use their own font and fit a phone`, async ({ page }) => {
    await page.setViewportSize({ width: 360, height: 740 });
    await open(page, app);
    for (const words of languages) {
      const { code, font } = words;
      await page.locator("select").selectOption(code);
      await answered(page, app, words);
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
  await page.goto("http://localhost:5174/nowhere");
  await page.getByRole("link", { name: "Go to the home page" }).click();
  await expect(page.getByRole("status")).toHaveText("Connected");
});

test("an unreachable backend is reported and can be retried", async ({ page }) => {
  await page.route("**/actuator/**", (route) => route.abort());
  await page.goto("http://localhost:5174");
  await expect(page.getByRole("status")).toContainText("Cannot reach the service");
  await page.unroute("**/actuator/**");
  await page.getByRole("button", { name: "Try again" }).click();
  await expect(page.getByRole("status")).toHaveText("Connected");
});
