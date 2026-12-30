import { expect, type Page, test } from "@playwright/test";
import { loginAsAdmin, loginWithSms, query } from "./people";

const OWNER = "http://localhost:5174";
const ADMIN = "http://localhost:5175";
const NEXT_YEAR = `${new Date().getFullYear() + 1}-12-30`;

/** A real picture, because the server looks inside every file. */
async function picture(page: Page) {
  return { name: "photo.jpg", mimeType: "image/jpeg", buffer: await page.screenshot({ type: "jpeg", quality: 40 }) };
}

async function upload(page: Page, type: string, ends?: string) {
  const paper = page.getByTestId(`paper-${type}`);
  if (ends) await paper.getByLabel(/^Date on which it ends/).fill(ends);
  await paper.locator("input[type=file]").setInputFiles(await picture(page));
  await expect(paper.getByText("Received")).toBeVisible();
}

const menu = (page: Page, name: string) => page.getByRole("navigation").getByRole("link", { name, exact: true }).click();

async function decide(admin: Page, list: string, name: string, choice: string, enter?: () => Promise<unknown>) {
  await admin.goto(`${ADMIN}/${list}`);
  await admin.getByRole("link", { name }).click();
  await admin.getByRole("radio", { name: choice }).check();
  await enter?.();
  await admin.getByRole("button", { name: "Save decision" }).click();
  await expect(admin.getByText("Saved", { exact: true })).toBeVisible();
}

test("a company registers with its bank account, van and driver, and an admin checks everything", async ({ page, browser }) => {
  test.setTimeout(120_000);
  const phone = await loginWithSms(page, OWNER);
  const number = phone.slice(-4);
  const owner = `Test Owner ${number}`;
  const company = `Test Travels ${number}`;
  const plate = `PZ-${number}`;

  // The company
  await expect(page.getByText("Register your company or van").first()).toBeVisible();
  await menu(page, "My registration");
  await page.getByRole("radio", { name: "A registered business" }).check();
  await page.getByLabel("Full name as on the identity card").fill(owner);
  await page.getByLabel("Identity card number").fill("123");
  await page.getByLabel("Business name").fill(company);
  await page.getByLabel("Business registration number").fill("PV 0000");
  await page.getByLabel("Address").fill("1 Test Road");
  await page.getByLabel("Town").fill("Jaffna");
  await page.getByRole("button", { name: "Save" }).click();
  await expect(page.getByLabel("Identity card number")).toHaveAttribute("aria-invalid", "true");
  await page.getByLabel("Identity card number").fill("200000000000");
  await page.getByRole("button", { name: "Save" }).click();
  const send = page.getByRole("button", { name: "Send for checking" });
  await expect(send).toBeDisabled();
  for (const type of ["IDENTITY_FRONT", "IDENTITY_BACK", "ADDRESS_PROOF", "BUSINESS_REGISTRATION"]) await upload(page, type);
  await send.click();
  await expect(page.getByText("Being checked", { exact: true })).toBeVisible();

  // The bank account
  await menu(page, "Bank account");
  await upload(page, "BANK_PROOF");
  await page.getByLabel("Bank", { exact: true }).selectOption({ index: 1 });
  await page.getByLabel("Branch", { exact: true }).fill("Jaffna");
  await page.getByLabel("Branch code, 3 digits").fill("001");
  await page.getByLabel("Account number").fill(`10${Date.now()}`);
  await page.getByLabel("Name on the account").fill(owner);
  await page.getByRole("button", { name: "Send for checking" }).click();
  await expect(page.getByText("Being checked", { exact: true })).toBeVisible();

  // The van
  await menu(page, "Vehicles");
  await page.getByLabel("Brand").selectOption("Toyota");
  await page.getByLabel("Model", { exact: true }).selectOption({ index: 1 });
  const variant = page.getByLabel("Model code");
  if ((await variant.inputValue()) === "") await variant.selectOption({ index: 1 });
  await page.getByLabel("Year").fill("2015");
  await page.getByLabel("Registration number").fill(plate);
  await page.getByLabel("Passenger seats on the registration").fill("9");
  await page.getByRole("button", { name: "Save" }).click();
  await expect(page.getByRole("heading", { level: 1, name: plate })).toBeVisible();
  await upload(page, "REGISTRATION");
  await upload(page, "INSURANCE", NEXT_YEAR);
  await upload(page, "REVENUE_LICENCE", NEXT_YEAR);
  const photo = await picture(page);
  for (const view of ["Front", "Back", "Left side", "Right side", "Inside, front", "Inside, seats"]) {
    const input = page.getByRole("button", { name: `Upload: ${view}`, exact: true }).locator("xpath=preceding-sibling::input[1]");
    await input.setInputFiles(photo);
    await expect(page.getByRole("button", { name: `Send a new one: ${view}`, exact: true })).toBeVisible();
  }
  await page.getByRole("button", { name: /^Seat 1,/ }).click();
  await page.getByRole("button", { name: "Save layout" }).click();
  await expect(page.getByRole("button", { name: /^Seat 1, .*[Ll]adies/ })).toBeVisible();
  await page.getByRole("button", { name: "Send for checking" }).click();
  await expect(page.getByText("Being checked", { exact: true })).toBeVisible();

  // The owner drives the van
  await menu(page, "Drivers");
  await page.getByRole("button", { name: "I drive myself" }).click();
  await page.getByLabel("Driving licence number").fill(`B${phone.slice(-7)}`);
  await page.getByRole("button", { name: "Save", exact: true }).click();
  await upload(page, "LICENCE_FRONT", NEXT_YEAR);
  await upload(page, "LICENCE_BACK");
  await upload(page, "PHOTO");
  await page.getByRole("button", { name: "Send for checking" }).click();
  await expect(page.getByText("Being checked", { exact: true }).first()).toBeVisible();
  await menu(page, "Vehicles");
  await page.getByRole("link", { name: plate }).click();
  await page.getByLabel("Driver", { exact: true }).selectOption({ label: owner });
  await page.getByRole("button", { name: "Make main driver" }).click();
  await expect(page.getByRole("button", { name: `End: ${owner}` })).toBeVisible();

  // The admin
  const admin = await (await browser.newContext()).newPage();
  await loginAsAdmin(admin);
  await expect(admin.getByRole("link", { name: "See the list: Vehicles" })).toBeVisible();
  await admin.goto(`${ADMIN}/companies`);
  await admin.getByRole("link", { name: company }).click();
  await expect(admin.getByRole("img", { name: "Identity card, front" })).toBeVisible();
  await admin.getByRole("radio", { name: "Ask for a correction" }).check();
  await admin.getByRole("button", { name: "Save decision" }).click();
  await expect(admin.getByText("Write why, so that the person knows what to do.")).toBeVisible();
  await admin.getByRole("checkbox", { name: "Identity card, front" }).check();
  await admin.getByLabel("Message to the person").fill("Please send a sharper photo.");
  await admin.getByRole("button", { name: "Save decision" }).click();
  await expect(admin.getByText("Saved", { exact: true })).toBeVisible();

  await menu(page, "My registration");
  await page.reload();
  await expect(page.getByText("Please send a sharper photo.")).toBeVisible();
  await expect(page.getByTestId("paper-IDENTITY_FRONT").getByText("Send again")).toBeVisible();
  await upload(page, "IDENTITY_FRONT");
  await page.getByRole("button", { name: "Send for checking" }).click();
  await expect(page.getByText("Being checked", { exact: true })).toBeVisible();

  await decide(admin, "companies", company, "Approve");
  await decide(admin, "bank-accounts", company, "Approve");
  await decide(admin, "drivers", owner, "Approve", async () => {
    await admin.getByLabel("Vehicle classes on the licence").fill("B, D1");
    await admin.getByLabel("Licence ends on").fill(NEXT_YEAR);
  });
  await decide(admin, "vehicles", plate, "Approve", async () => {
    await admin.getByLabel("Seats printed on the registration").fill("10");
    await admin.getByLabel("Passenger seats that may be sold").fill("10");
    await admin.getByRole("checkbox", { name: "The printed number counts the driver" }).check();
    await admin.getByRole("button", { name: "Save decision" }).click();
    await expect(admin.getByText("They cannot be more than the registration shows", { exact: false })).toBeVisible();
    await admin.getByLabel("Passenger seats that may be sold").fill("9");
  });
  await admin.context().close();

  // What the company sees now
  await page.goto(OWNER);
  await expect(page.getByText("Nothing is waiting for you.")).toBeVisible();
  await menu(page, "Vehicles");
  const card = page.getByRole("link", { name: plate });
  await expect(card).toContainText("Verified");
  await expect(card).toContainText("9");
  expect(query(`SELECT verified_passenger_seats FROM vehicles WHERE registration_number = '${plate}'`)).toBe("9");

  // Every page fits a phone in every language
  await card.click();
  await page.setViewportSize({ width: 360, height: 740 });
  const paths = [new URL(page.url()).pathname, "/", "/registration", "/bank-account", "/vehicles", "/drivers"];
  // A part of a page that is still loading must not add a second main heading
  let release = () => {};
  const held = new Promise<void>((done) => {
    release = done;
  });
  await page.route(/vehicle-catalogue/, async (route) => {
    await held;
    await route.continue();
  });
  await page.goto(`${OWNER}/vehicles`);
  await expect(page.getByRole("heading", { name: "Vehicles", exact: true })).toBeVisible();
  await expect(page.getByText("Loading")).toBeVisible();
  expect(await page.locator("main h1").count()).toBe(1);
  release();
  await expect(page.getByText("Loading")).toHaveCount(0);
  await page.unroute(/vehicle-catalogue/);
  for (const path of paths) {
    await page.goto(`${OWNER}${path}`);
    await expect(page.locator("main h1")).toBeVisible();
    await expect(page.getByText("Loading")).toHaveCount(0);
    for (const language of ["ta", "si", "en"]) {
      await page.locator("header select").selectOption(language);
      const overflow = await page.evaluate(() => document.documentElement.scrollWidth - document.documentElement.clientWidth);
      expect(overflow, `${path} ${language}`).toBe(0);
    }
  }
});
