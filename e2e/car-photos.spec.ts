import { expect } from "@playwright/test";
import { test } from "./accessible";
import { buy, publishTrip } from "./car-trip";
import { loginWithSms } from "./people";
import { close } from "./ready-car";
import { expectToFitAPhone } from "./registration";
import { shot } from "./trip-on-sale";

const SITE = "http://localhost:5173";

test.afterEach(close);

test("a passenger sees the car first, and its owner and plate later", async ({ page: owner, browser }) => {
  test.setTimeout(90_000);
  const { trip } = await publishTrip(owner);
  // The company of this test has no files, so the browser gets drawn pictures. The server has a test of its own.
  const guest = await (await browser.newContext()).newPage();
  const asked: string[] = [];
  await guest.route(/car-sharing\/.*photo/, async (route) => {
    const path = new URL(route.request().url()).pathname;
    asked.push(path.split("/").slice(4).join("/"));
    const [colour, text] = path.endsWith("OWNER") || path.endsWith("owner-photo") ? ["#8fb3d9", ""] : ["#5f7d64", path.split("/").at(-1)];
    await route.fulfill({
      contentType: "image/svg+xml",
      headers: { "Access-Control-Allow-Origin": "*" },
      body: `<svg xmlns="http://www.w3.org/2000/svg" width="800" height="500"><rect width="800" height="500" fill="${colour}"/><text x="60" y="260" font-size="60" fill="#fff">${text}</text></svg>`,
    });
  });
  await guest.goto(`${SITE}/cars/${trip}`);
  await expect(guest.getByRole("img", { name: /: Left side$/ })).toBeVisible();
  await guest.getByRole("button", { name: "Inside, seats" }).click();
  await expect(guest.getByRole("img", { name: /: Inside, seats$/ })).toBeVisible();
  expect(asked.filter((path) => path.includes("owner"))).toEqual([]);

  await loginWithSms(guest, SITE);
  await guest.goto(`${SITE}/cars/${trip}`);
  await expect(guest.getByRole("img", { name: /^Photo of / })).toBeVisible();
  await shot(guest, "car-photos");
  await expectToFitAPhone(guest, SITE, [`/cars/${trip}`]);
  const booking = await buy(guest, trip);
  await expect(guest.getByRole("img", { name: /^Photo of / })).toBeVisible();
  expect(asked).toContain(`${booking.replace("/car-bookings/", "bookings/")}/photos/CAR`);
  await guest.context().close();
});
