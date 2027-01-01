import { expect } from "@playwright/test";
import { test } from "./accessible";
import { loginAsAdmin, loginWithSms, query } from "./people";
import { ADMIN, decide, expectToFitAPhone, NEXT_YEAR, upload, uploadPhotos } from "./registration";

const PASSENGER = "http://localhost:5173";

test("a person registers to share a car, and an admin checks and approves both", async ({ page, browser }) => {
  test.setTimeout(120_000);
  await page.goto(PASSENGER);
  await page.getByRole("button", { name: "Car Sharing" }).click();
  await page.getByRole("link", { name: "Share your car" }).click();
  await expect(page.getByRole("heading", { name: "What you need" })).toBeVisible();
  const phone = await loginWithSms(page, PASSENGER);
  const number = phone.slice(-4);
  const owner = `Test Sharer ${number}`;
  const plate = `CZ-${number}`;

  // Step 1: the person. There is no question about an address.
  await page.goto(`${PASSENGER}/share-your-car`);
  await page.getByRole("link", { name: "Register as a car owner" }).click();
  await page.getByLabel("Full name as on the identity card").fill(owner);
  await page.getByLabel("Identity card number").fill("200000000000");
  await page.getByRole("button", { name: "Save" }).click();
  await expect(page.getByLabel("Emergency contact")).toHaveAttribute("aria-invalid", "true");
  await page.getByLabel("Emergency contact").fill("077 123 4567");
  await page.getByRole("button", { name: "Save" }).click();
  await upload(page, "IDENTITY_FRONT");
  await upload(page, "IDENTITY_BACK");
  await expect(page.getByTestId("paper-ADDRESS_PROOF")).toHaveCount(0);

  // Step 2: licence and bank account
  await page.getByRole("link", { name: "Next: licence and bank" }).click();
  await page.getByLabel("Driving licence number").fill(`B${phone.slice(-7)}`);
  await page.getByRole("button", { name: "Save", exact: true }).click();
  await upload(page, "LICENCE_FRONT", NEXT_YEAR);
  await upload(page, "LICENCE_BACK");
  await upload(page, "PHOTO");
  await upload(page, "BANK_PROOF");
  await page.getByLabel("Bank", { exact: true }).selectOption({ index: 1 });
  await page.getByLabel("Branch", { exact: true }).fill("Jaffna");
  await page.getByLabel("Branch code, 3 digits").fill("001");
  await page.getByLabel("Account number").fill(`20${Date.now()}`);
  await page.getByLabel("Name on the account").fill(owner);
  await page.getByRole("button", { name: "Send for checking" }).click();
  await expect(page.getByText("Being checked", { exact: true })).toBeVisible();

  // Step 3: the car, with only its normal vehicle insurance
  await page.getByRole("link", { name: "Next: your car" }).click();
  const model = `Test Model ${number}`;
  await page.getByLabel("Brand, model and year").fill(model);
  await page.getByRole("button", { name: "Ask us to add it" }).click();
  await expect(page.getByText("We are checking this.", { exact: false })).toBeVisible();
  await page.getByLabel("Model", { exact: true }).selectOption("Toyota Prius");
  await page.getByLabel("Year", { exact: true }).fill("2016");
  await page.getByLabel("Registration number").fill(plate);
  await page.getByLabel("Seats, with the driver").fill("5");
  await page.getByRole("button", { name: "Save" }).click();
  await upload(page, "REGISTRATION");
  await upload(page, "INSURANCE", NEXT_YEAR);
  await page.getByRole("link", { name: "Next: features" }).click();
  await expect(page.getByText("Still needed: Papers and photos of the car")).toBeVisible();
  await expect(page.getByRole("button", { name: "Send for checking" })).toHaveCount(0);
  await page.goBack();
  await upload(page, "REVENUE_LICENCE", NEXT_YEAR);
  await uploadPhotos(page);

  // Step 4: features, and everything is sent
  await page.getByRole("link", { name: "Next: features" }).click();
  await page.getByRole("checkbox", { name: "Airbags" }).check();
  await page.getByLabel("Gears").selectOption("Automatic");
  await page.getByLabel("Large bags that fit").fill("2");
  await page.getByRole("button", { name: "Send for checking" }).click();
  await expect(page.getByText("We are checking your registration.", { exact: false })).toBeVisible();
  await expect(page.getByText("Being checked", { exact: true })).toHaveCount(5);
  expect(query(`SELECT declared_passenger_seats, transmission FROM vehicles WHERE registration_number = '${plate}'`)).toBe("4|AUTOMATIC");

  // The admin: the papers first, then the person and the car
  const admin = await (await browser.newContext()).newPage();
  await loginAsAdmin(admin);
  await expect(admin.getByRole("link", { name: "See the list: Car owners" })).toBeVisible();
  await admin.goto(`${ADMIN}/shared-cars`);
  await admin.getByRole("button", { name: `Refuse: ${model}` }).click();
  await expect(admin.getByText(model)).toHaveCount(0);
  await admin.goto(`${ADMIN}/car-owners`);
  await admin.getByRole("link", { name: owner }).click();
  await admin.getByRole("radio", { name: "Approve" }).check();
  await admin.getByRole("button", { name: "Save decision" }).click();
  await expect(admin.getByText("A paper of this registration is not approved yet.")).toBeVisible();
  await decide(admin, "companies", owner, "Approve");
  await decide(admin, "bank-accounts", owner, "Approve");
  await decide(admin, "drivers", owner, "Approve", async () => {
    await admin.getByLabel("Vehicle classes on the licence").fill("B");
    await admin.getByLabel("Licence ends on").fill(NEXT_YEAR);
  });
  await decide(admin, "vehicles", plate, "Approve", async () => {
    await admin.getByLabel("Seats printed on the registration").fill("5");
    await admin.getByRole("checkbox", { name: "The printed number counts the driver" }).check();
    await admin.getByLabel("Passenger seats that may be sold").fill("4");
  });
  await decide(admin, "car-owners", owner, "Approve");
  await decide(admin, "shared-cars", plate, "Approve", async () => {
    await admin.getByLabel("Passenger seats that may be shared").fill("5");
    await admin.getByRole("button", { name: "Save decision" }).click();
    await expect(admin.getByText("not more than were confirmed", { exact: false })).toBeVisible();
    await admin.getByLabel("Passenger seats that may be shared").fill("3");
  });
  await expectToFitAPhone(admin, ADMIN, [new URL(admin.url()).pathname, "/car-owners", "/shared-cars"]);
  await admin.context().close();

  await page.reload();
  await expect(page.getByText("You are approved as a car owner.")).toBeVisible();
  await expect(page.getByText("3 seats may be offered on a trip")).toBeVisible();
  const car = query(`SELECT id FROM vehicles WHERE registration_number = '${plate}'`);
  const base = "/share-your-car";
  // Parts of a page that are still loading must not add a second main heading
  let release = () => {};
  const held = new Promise<void>((done) => {
    release = done;
  });
  await page.route(/variants|model-requests/, async (route) => {
    await held;
    await route.continue();
  });
  await page.goto(`${PASSENGER}${base}/cars/new`);
  await expect(page.getByRole("heading", { name: "Your car", exact: true })).toBeVisible();
  await expect(page.getByText("Loading")).toHaveCount(2);
  expect(await page.locator("main h1").count()).toBe(1);
  release();
  await expectToFitAPhone(page, PASSENGER, [base, `${base}/about`, `${base}/licence`, `${base}/cars/new`, `${base}/cars/${car}`, `${base}/cars/${car}/features`]);
});
