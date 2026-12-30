import { expect, type Page } from "@playwright/test";

export const ADMIN = "http://localhost:5175";
export const NEXT_YEAR = `${new Date().getFullYear() + 1}-12-30`;

/** A real picture, because the server looks inside every file. */
export async function picture(page: Page) {
  return { name: "photo.jpg", mimeType: "image/jpeg", buffer: await page.screenshot({ type: "jpeg", quality: 40 }) };
}

export async function upload(page: Page, type: string, ends?: string) {
  const paper = page.getByTestId(`paper-${type}`);
  if (ends) await paper.getByLabel(/^Date on which it ends/).fill(ends);
  await paper.locator("input[type=file]").setInputFiles(await picture(page));
  await expect(paper.getByText("Received")).toBeVisible();
}

export const menu = (page: Page, name: string) => page.getByRole("navigation").getByRole("link", { name, exact: true }).click();

export async function decide(admin: Page, list: string, name: string, choice: string, enter?: () => Promise<unknown>) {
  await admin.goto(`${ADMIN}/${list}`);
  await admin.getByRole("link", { name }).click();
  await admin.getByRole("radio", { name: choice }).check();
  await enter?.();
  await admin.getByRole("button", { name: "Save decision" }).click();
  await expect(admin.getByText("Saved", { exact: true })).toBeVisible();
}

export async function uploadPhotos(page: Page) {
  const photo = await picture(page);
  for (const view of ["Front", "Back", "Left side", "Right side", "Inside, front", "Inside, seats"]) {
    const input = page.getByRole("button", { name: `Upload: ${view}`, exact: true }).locator("xpath=preceding-sibling::input[1]");
    await input.setInputFiles(photo);
    await expect(page.getByRole("button", { name: `Send a new one: ${view}`, exact: true })).toBeVisible();
  }
}

/** No page may be wider than a phone, in any language. */
export async function expectToFitAPhone(page: Page, address: string, paths: string[]) {
  await page.setViewportSize({ width: 360, height: 740 });
  for (const path of paths) {
    await page.goto(`${address}${path}`);
    await expect(page.locator("main h1")).toBeVisible();
    await expect(page.getByText("Loading")).toHaveCount(0);
    for (const language of ["ta", "si", "en"]) {
      await page.locator("header select").selectOption(language);
      const overflow = await page.evaluate(() => document.documentElement.scrollWidth - document.documentElement.clientWidth);
      expect(overflow, `${path} ${language}`).toBe(0);
    }
  }
}
