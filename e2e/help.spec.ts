import { expect } from "@playwright/test";
import { test } from "./accessible";
import { loginAsAdmin, loginWithSms, query } from "./people";
import { expectToFitAPhone } from "./registration";
import { day, shot, tripOnSale } from "./trip-on-sale";

const PASSENGER = "http://localhost:5173";
const ADMIN = "http://localhost:5175";

test("a passenger reports an emergency and asks for help, and the team answers", async ({ browser }) => {
  test.setTimeout(120_000);
  const trip = tripOnSale(`+9477${String(Date.now()).slice(-7)}`, day(255 + (Math.floor(Date.now() / 1000) % 20)));
  const passenger = await (await browser.newContext()).newPage();
  // The numbers are there without logging in
  await passenger.goto(`${PASSENGER}/help`);
  await passenger.getByRole("button", { name: /^Emergency/ }).click();
  await expect(passenger.getByRole("link", { name: "Call the police, 119" })).toHaveAttribute("href", "tel:119");
  await expect(passenger.getByRole("link", { name: "Call an ambulance, 1990" })).toHaveAttribute("href", "tel:1990");
  await expect(passenger.getByRole("button", { name: "Alert our team without a call" })).toBeHidden();

  await passenger.goto(`${PASSENGER}/my-trips`);
  await loginWithSms(passenger);
  await passenger.goto(`${PASSENGER}/trips/${trip.id}/book?seats=3`);
  await passenger.getByLabel("Full name").fill("Priya Help");
  await passenger.getByRole("radio", { name: "Man", exact: true }).check();
  await passenger.getByRole("button", { name: "Continue to payment" }).click();
  await passenger.getByRole("checkbox", { name: "I understand that my van may change" }).check();
  await passenger.getByRole("button", { name: /^Pay/ }).click();
  await passenger.getByRole("button", { name: /works|Pay/ }).first().click();
  await passenger.getByRole("link", { name: "Get help" }).click();

  const admin = await (await browser.newContext()).newPage();
  await loginAsAdmin(admin);
  await admin.goto(ADMIN);

  await passenger.getByRole("button", { name: /^Emergency/ }).click();
  await shot(passenger, "help-emergency");
  await passenger.getByRole("button", { name: "Alert our team without a call" }).click();
  await expect(passenger.getByText("Our team has your alert.")).toBeVisible();
  // It appears by itself on the dashboard that was already open
  const banner = admin.getByRole("link", { name: /Emergency reported on a trip/ }).first();
  await expect(banner).toBeVisible({ timeout: 20_000 });
  await shot(admin, "help-dashboard");
  await expect(admin).toHaveTitle(/^\(!\)/);
  // It rings on every page until somebody takes it
  await admin.goto(`${ADMIN}/places`);
  await expect(admin.getByRole("alert")).toContainText("Emergency reported on a trip");
  await admin.getByRole("button", { name: "I take care of it" }).click();
  await expect(admin.getByRole("alert")).toHaveCount(0);
  await expect(admin).not.toHaveTitle(/^\(!\)/);
  await admin.goto(ADMIN);
  await expect(banner).toContainText("takes care of it");
  await banner.click();
  await expect(admin.getByRole("heading", { name: "Emergency" })).toBeVisible();
  await expect(admin.getByRole("link", { name: /^Call \+94/ })).toBeVisible();
  await admin.getByRole("button", { name: "Show where the van is" }).click();
  await expect(admin.getByText("The van has not sent a place.")).toBeVisible();
  await shot(admin, "help-case");
  await admin.getByLabel("What was done? Only the team sees it.").fill("Called the passenger, all is well.");
  await admin.getByRole("button", { name: "Close", exact: true }).click();
  await expect(admin.getByText("Closed", { exact: true })).toBeVisible();
  expect(Number(query("SELECT count(*) FROM audit_logs WHERE action = 'SEE_PLACE'"))).toBeGreaterThan(0);

  // An ordinary question
  await passenger.reload();
  await passenger.getByRole("link", { name: "Something I left in the van" }).click();
  await passenger.getByLabel("What happened?").fill("My blue bag");
  await passenger.getByRole("button", { name: "Send" }).click();
  await passenger.waitForURL(/\/help\/[0-9a-f-]{36}$/);
  await expect(passenger.getByText("My blue bag")).toBeVisible();
  const address = passenger.url();

  await admin.getByRole("link", { name: "Help", exact: true }).click();
  await admin.getByRole("link", { name: /My blue bag/ }).first().click();
  await admin.getByLabel("Answer", { exact: true }).fill("Ask the driver first");
  await admin.getByLabel("Note for the team only").check();
  await admin.getByRole("button", { name: "Save the note" }).click();
  await expect(admin.getByText("Ask the driver first")).toBeVisible();
  await admin.getByLabel("Note for the team only").uncheck();
  await admin.getByLabel("Answer", { exact: true }).fill("The driver has your bag.");
  await admin.getByRole("button", { name: "Send" }).click();
  await expect(admin.getByText("The driver has your bag.")).toBeVisible();
  await expectToFitAPhone(admin, ADMIN, ["/help", new URL(admin.url()).pathname]);

  await passenger.goto(address);
  await expect(passenger.getByText("The driver has your bag.")).toBeVisible();
  await expect(passenger.getByText("Ask the driver first")).toBeHidden();
  await expect(passenger.getByText("Called the passenger, all is well.")).toBeHidden();
  await shot(passenger, "help-answer");
  await expectToFitAPhone(passenger, PASSENGER, ["/help", "/help/new?topic=PAYMENT", new URL(address).pathname]);
});
