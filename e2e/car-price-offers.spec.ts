import { expect } from "@playwright/test";
import { test } from "./accessible";
import { loginWithSms, query } from "./people";
import { close, day, open, place, readyCar } from "./ready-car";
import { expectToFitAPhone } from "./registration";

const SITE = "http://localhost:5173";

test.afterEach(close);

test("a passenger and an owner agree on a price, and the passenger books at it", async ({ page: owner, browser }) => {
  test.setTimeout(90_000);
  const plate = readyCar(await loginWithSms(owner, SITE));
  open();
  await owner.goto(`${SITE}/share-your-car/trips/new`);
  await place(owner, "From", "Colombo");
  await place(owner, "To", "Jaffna");
  await owner.getByLabel("Date", { exact: true }).fill(day(6));
  await owner.getByLabel("Leaves at", { exact: true }).fill("07:00");
  await owner.getByRole("radio", { name: plate }).check();
  await owner.getByLabel("Seats you offer").fill("3");
  await owner.getByLabel("Price for a seat, LKR").fill("4500");
  await owner.getByRole("button", { name: "Publish trip" }).click();
  await expect(owner.getByText("0 of 3 seats booked")).toBeVisible();
  const trip = new URL(owner.url()).pathname.split("/").at(-1);

  // The passenger picks two seats and names a price
  const guest = await (await browser.newContext()).newPage();
  const phone = await loginWithSms(guest, SITE);
  query(`UPDATE users SET full_name = 'Priya Selvan' WHERE phone = '${phone}' RETURNING id`);
  await guest.goto(`${SITE}/cars/${trip}`);
  await guest.getByRole("button", { name: ", Free" }).first().click();
  await guest.getByRole("button", { name: ", Free" }).first().click();
  await guest.getByRole("link", { name: "Offer your own price" }).click();
  await expect(guest.getByText("You can offer between LKR 3,150 and LKR 4,500 for this trip.")).toBeVisible();
  const form = new URL(guest.url());
  await guest.getByLabel("Your price for a seat, LKR").fill("3000");
  await expect(guest.getByRole("button", { name: "Send my offer" })).toBeDisabled();
  await guest.getByLabel("Your price for a seat, LKR").fill("3950");
  await guest.getByRole("button", { name: "More" }).click();
  await expect(guest.getByText("LKR 8,000")).toBeVisible();
  await guest.getByLabel("Message, if you like").fill("We have small bags only.");
  await expectToFitAPhone(guest, SITE, [form.pathname + form.search]);
  await guest.goto(form.href);
  await guest.getByLabel("Your price for a seat, LKR").fill("4000");
  await guest.getByLabel("Message, if you like").fill("We have small bags only.");
  await guest.getByRole("button", { name: "Send my offer" }).click();
  await expect(guest.getByText("Waiting for an answer")).toBeVisible();
  const offer = new URL(guest.url()).pathname;

  // The page of the owner shows first what waits
  query(`UPDATE vehicle_documents SET expires_on = current_date + 20 WHERE document_type = 'REVENUE_LICENCE'
    AND vehicle_id = (SELECT id FROM vehicles WHERE registration_number = '${plate}')`);
  await owner.goto(`${SITE}/share-your-car`);
  await expect(owner.getByRole("heading", { level: 1 })).toHaveText(/^Hello, /);
  await expect(owner.getByText("New price offer: LKR 4,000 a seat")).toBeVisible();
  await expect(owner.getByText("Seats in talks: 2")).toBeVisible();
  await expect(owner.getByRole("link", { name: "Your rating" })).toContainText("No reviews yet");
  await expect(owner.getByRole("link", { name: "Next payout" })).toContainText("LKR 0");
  await expect(owner.getByRole("link", { name: `Revenue licence, ${plate} ends on` })).toBeVisible();
  if (process.env.SHOTS) await owner.screenshot({ path: `${process.env.SHOTS}/car-dashboard.png`, fullPage: true });
  await expectToFitAPhone(owner, SITE, ["/share-your-car"]);

  // The owner sees who asks and what is left, and answers with another price
  await owner.goto(`${SITE}/share-your-car/trips`);
  await owner.getByRole("link", { name: "Price offers that wait for your answer: 1" }).click();
  await owner.getByRole("link", { name: "Priya Selvan" }).click();
  await expect(owner.getByText("We have small bags only.")).toBeVisible();
  await expect(owner.getByText("LKR 7,200").first()).toBeVisible();
  const received = new URL(owner.url()).pathname;
  await expectToFitAPhone(owner, SITE, ["/share-your-car/offers", received]);
  await owner.goto(SITE + received);
  await owner.getByLabel("Your price for a seat, LKR").fill("4200");
  await owner.getByRole("button", { name: "Send this price" }).click();
  await expect(owner.getByText("Waiting for an answer")).toBeVisible();

  // The passenger accepts, picks seats again, pays the agreed price
  await guest.reload();
  await expect(guest.getByText("Your turn to answer")).toBeVisible();
  await expectToFitAPhone(guest, SITE, [offer, "/car-offers"]);
  await guest.goto(SITE + offer);
  await guest.getByRole("button", { name: "Accept LKR 4,200 a seat" }).click();
  await guest.getByRole("link", { name: "Choose seats and pay" }).click();
  await guest.getByRole("button", { name: ", Free" }).first().click();
  await expect(guest.getByRole("button", { name: "Book these seats" })).toBeDisabled();
  await guest.getByRole("button", { name: ", Free" }).first().click();
  await guest.getByRole("link", { name: "Book these seats" }).click();
  await guest.getByLabel("Full name").nth(1).fill("Arun Selvan");
  await guest.getByLabel("Mobile number").nth(1).fill("0771234567");
  await guest.getByRole("button", { name: "Continue to payment" }).click();
  await guest.getByRole("button", { name: "Pay LKR 8,400" }).click();
  await guest.getByRole("button", { name: "Payment works" }).click();
  await expect(guest.getByRole("heading", { name: "Your ticket" })).toBeVisible();
  await guest.goto(SITE + offer);
  await expect(guest.getByText("Booked", { exact: true })).toBeVisible();
  await owner.goto(SITE + received);
  await expect(owner.getByText("Booked", { exact: true })).toBeVisible();

  // Somebody else is refused
  const other = await (await browser.newContext()).newPage();
  await loginWithSms(other, SITE);
  await other.goto(`${SITE}/cars/${trip}`);
  await other.getByRole("button", { name: ", Free" }).first().click();
  await other.getByRole("link", { name: "Offer your own price" }).click();
  await other.getByRole("button", { name: "Send my offer" }).click();
  await expect(other.getByText("Waiting for an answer")).toBeVisible();
  await owner.goto(`${SITE}/share-your-car/offers`);
  await owner.getByRole("link", { name: "Your turn to answer" }).click();
  await owner.getByRole("button", { name: "Refuse" }).click();
  await owner.getByRole("button", { name: "Yes" }).click();
  await expect(owner.getByText("Refused").first()).toBeVisible();
  await other.reload();
  await expect(other.getByText("Refused").first()).toBeVisible();
  await guest.context().close();
  await other.context().close();
});
