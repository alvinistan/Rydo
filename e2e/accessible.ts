import { AxeBuilder } from "@axe-core/playwright";
import { test as base, expect, type Page } from "@playwright/test";

/** The rules of WCAG 2.2, level AA, that a program can check. */
export async function checkAccessibility(page: Page) {
  // Colours in the middle of a change are not the colours that people read.
  await page.evaluate(() => Promise.allSettled(document.getAnimations().filter((one) => one instanceof CSSTransition).map((one) => one.finished)));
  const { violations } = await new AxeBuilder({ page }).withTags(["wcag2a", "wcag2aa", "wcag21a", "wcag21aa", "wcag22aa"]).analyze();
  const found = violations.flatMap((rule) => rule.nodes.map((node) => `${rule.id}: ${node.html.slice(0, 200)} ${(node.any[0] ?? node.all[0] ?? node.none[0])?.message ?? ""}`));
  expect(found, page.url()).toEqual([]);
  // Also on a small phone, or with large letters, nobody has to move the page sideways to read it.
  const size = page.viewportSize();
  await page.setViewportSize({ width: 360, height: 740 });
  const wide = await page.evaluate(() => document.documentElement.scrollWidth - document.documentElement.clientWidth);
  if (size) await page.setViewportSize(size);
  expect(wide, `${page.url()} is too wide for a small phone`).toBeLessThanOrEqual(0);
}

/** Every test ends with a check of the pages that are still open. */
export const test = base.extend<{ accessible: void }>({
  accessible: [
    async ({ context }, use) => {
      await use();
      for (const page of context.pages()) if (page.url().startsWith("http")) await checkAccessibility(page);
    },
    { auto: true },
  ],
});
