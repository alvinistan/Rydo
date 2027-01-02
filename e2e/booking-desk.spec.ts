import { type Browser, expect, type Page } from "@playwright/test";
import { test } from "./accessible";
import { buy, publishTrip } from "./car-trip";
import { loginAsAdmin, loginWithSms, query } from "./people";
import { close } from "./ready-car";
import { day, putOnSale, shot, tripOnSale } from "./trip-on-sale";

const PASSENGER = "http://localhost:5173";
const ADMIN = "http://localhost:5175";

async function fits(page: Page) {
  for (const language of ["ta", "si", "en"]) {
    await page.locator("header select").selectOption(language);
    expect(await page.evaluate(() => document.documentElement.scrollWidth - document.documentElement.clientWidth), language).toBe(0);
  }
}

test("an admin finds a passenger by NIC, holds the ticket, books another date with the token and cancels", async ({ browser }: { browser: Browser }) => {
  test.setTimeout(150_000);
  const phone = `+9477${String(Date.now()).slice(-7)}`;
  const first = 200 + (Math.floor(Date.now() / 1000) % 20);
  const trip = tripOnSale(phone, day(first));
  const other = putOnSale(phone, day(first + 30), "B");
  const nic = `9${String(Date.now()).slice(-8)}V`.replace(/^9\d{4}/, "90123");

  const passenger = await (await browser.newContext({ viewport: { width: 360, height: 740 } })).newPage();
  await passenger.goto(`${PASSENGER}/my-trips`);
  await expect(passenger.getByRole("heading", { name: "What is your mobile number?" })).toBeVisible();
  await loginWithSms(passenger);
  await passenger.goto(`${PASSENGER}/trips/${trip.id}/book?seats=3`);
  await passenger.getByLabel("Full name").fill("Desk Person");
  await passenger.getByRole("radio", { name: "Man", exact: true }).check();
  await passenger.getByRole("button", { name: "Continue to payment" }).click();
  await passenger.getByRole("checkbox", { name: "I understand that my van may change" }).check();
  await passenger.getByRole("button", { name: "Pay LKR 4,800" }).click();
  await passenger.getByRole("button", { name: "Payment works" }).click();
  await expect(passenger.getByRole("heading", { name: "Your seats are booked" })).toBeVisible();
  const reference = query(`SELECT reference FROM bookings WHERE trip_id = '${trip.id}'`);
  await passenger.goto(`${PASSENGER}/account`);
  await passenger.getByLabel("NIC number").fill(nic);
  await passenger.getByRole("button", { name: "Save the NIC number" }).click();
  await expect(passenger.getByText(`Saved, ending with ${nic.slice(-4)}`)).toBeVisible();
  await fits(passenger);
  await shot(passenger, "account-nic");

  const admin = await (await browser.newContext({ viewport: { width: 1280, height: 900 } })).newPage();
  await loginAsAdmin(admin);
  await admin.getByRole("link", { name: "Booking Management" }).click();
  await admin.getByLabel("Search with").selectOption({ label: "NIC number" });
  await admin.getByLabel("Number", { exact: true }).fill(nic.toLowerCase());
  await admin.getByRole("button", { name: "Search" }).click();
  await expect(admin.getByText(`NIC ending ${nic.slice(-4)}`, { exact: false })).toBeVisible();
  expect(admin.url()).not.toContain(nic);
  await admin.setViewportSize({ width: 360, height: 740 });
  await fits(admin);
  await admin.setViewportSize({ width: 1280, height: 900 });
  await shot(admin, "desk-person");

  // Hold the ticket
  await admin.getByRole("link", { name: reference }).click();
  await admin.getByRole("button", { name: "Hold the ticket" }).click();
  await admin.getByLabel("Reason").fill("The passenger called");
  await admin.getByRole("button", { name: "Hold the ticket" }).last().click();
  await expect(admin.getByText("Hold this ticket and create a token?")).toBeVisible();
  await shot(admin, "desk-hold");
  await admin.getByRole("button", { name: "Yes, hold it" }).click();
  await expect(admin.getByText("The ticket is on hold. The passenger gets the token by SMS.")).toBeVisible();
  await expect(admin.getByText("Ticket put on hold")).toBeVisible();

  // Use the token for another date at the same price
  await admin.getByRole("button", { name: "Choose a trip with the token" }).click();
  await admin.getByLabel("Only on this day").fill(day(first + 30));
  await admin.getByRole("radio").check();
  await admin.getByLabel("Reason").fill("New date by phone");
  await admin.getByRole("button", { name: "Move the booking" }).click();
  await admin.getByRole("button", { name: "Yes, move the seats" }).click();
  await expect(admin.getByText("Done.", { exact: false })).toBeVisible();
  const next = query(`SELECT reference FROM bookings WHERE trip_id = '${other}'`);
  await admin.getByRole("link", { name: `Booking ${next}` }).click();

  // Cancel it with another amount
  await admin.getByRole("button", { name: "Cancel and refund" }).click();
  await admin.getByRole("radio", { name: /Another amount/ }).check();
  await admin.getByLabel("Amount to send back").fill("3000");
  await admin.getByLabel("Reason").fill("Agreed on the phone");
  await admin.getByRole("button", { name: "Cancel and refund" }).last().click();
  await admin.setViewportSize({ width: 360, height: 740 });
  await fits(admin);
  await admin.setViewportSize({ width: 1280, height: 900 });
  await shot(admin, "desk-cancel");
  await admin.getByRole("button", { name: "Yes, cancel and refund" }).click();
  await expect(admin.getByText("The booking is cancelled.")).toBeVisible();
  await expect(admin.getByText("Agreed on the phone")).toBeVisible();
  await expect(admin.getByText("LKR 3,000").first()).toBeVisible();
  await shot(admin, "desk-cancelled");
  expect(query(`SELECT r.amount::int || ' ' || r.reason FROM refunds r JOIN bookings b ON b.id = r.booking_id WHERE b.reference = '${next}'`)).toBe("3000 TEAM_CANCELLED");

  // The list of held tickets and the rules
  await admin.goto(`${ADMIN}/ticket-holds`);
  await expect(admin.getByRole("link", { name: /^RH-/ }).first()).toBeVisible();
  await expect(admin.getByLabel("A token is valid for, in months")).toHaveValue("6");
  await shot(admin, "desk-holds");
  await admin.setViewportSize({ width: 360, height: 740 });
  await fits(admin);
});

test("an admin finds a shared car booking in the same place and cancels it with a part of the money", async ({ page: owner, browser }) => {
  test.setTimeout(150_000);
  const { trip } = await publishTrip(owner);
  const guest = await (await browser.newContext()).newPage();
  const phone = await loginWithSms(guest, PASSENGER);
  const page = await buy(guest, trip);
  const reference = query(`SELECT reference FROM cs_bookings WHERE id = '${page.split("/").at(-1)}'`);

  const admin = await (await browser.newContext({ viewport: { width: 1280, height: 900 } })).newPage();
  await loginAsAdmin(admin);
  await admin.goto(`${ADMIN}/bookings`);
  await admin.getByLabel("Number", { exact: true }).fill(phone);
  await admin.getByRole("button", { name: "Search" }).click();
  await admin.getByRole("link", { name: reference }).click();
  await expect(admin.getByText(phone)).toBeVisible();
  await admin.getByRole("button", { name: "Cancel and refund" }).click();
  await admin.getByRole("radio", { name: /Another amount/ }).check();
  await admin.getByLabel("Percent of the price to send back").fill("50");
  await admin.getByLabel("Reason").fill("Agreed on the phone");
  await admin.getByRole("button", { name: "Cancel and refund" }).last().click();
  await admin.setViewportSize({ width: 360, height: 740 });
  await fits(admin);
  await admin.setViewportSize({ width: 1280, height: 900 });
  await shot(admin, "desk-car");
  await admin.getByRole("button", { name: "Yes, cancel and refund" }).click();
  await expect(admin.getByText("The booking is cancelled.")).toBeVisible();
  await expect(admin.getByText("Agreed on the phone")).toBeVisible();
  expect(
    query(`SELECT b.status || ' ' || r.reason || ' ' || (r.amount * 2 = p.amount) FROM refunds r JOIN payments p ON p.id = r.payment_id JOIN cs_bookings b ON b.id = p.cs_booking_id WHERE b.reference = '${reference}'`),
  ).toBe("CANCELLED TEAM_CANCELLED true");
  close();
});
