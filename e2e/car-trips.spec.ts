import { expect, type Page, test } from "@playwright/test";
import { loginWithSms, query } from "./people";
import { readyCompany } from "./ready-company";
import { expectToFitAPhone } from "./registration";

const PASSENGER = "http://localhost:5173";
const STAFF = "(SELECT user_id FROM user_roles WHERE role_code = 'ADMIN' LIMIT 1)";
const day = (ahead: number) => new Date(Date.now() + 5.5 * 3_600_000 + ahead * 86_400_000).toISOString().slice(0, 10);

/** The registration for Car Sharing and its checks have a test of their own. */
function readyCar(phone: string) {
  const { plate } = readyCompany(phone);
  query(`
    WITH company AS (SELECT o.id FROM owners o JOIN users u ON u.id = o.user_id WHERE u.phone = '${phone}')
    INSERT INTO owner_bank_accounts (owner_id, bank_code, branch_code, branch_name, account_number_encrypted, account_last4, account_fingerprint, proof_storage_key, holder_name)
      SELECT id, '7010', '001', 'Test', 'x', '0000', id::text, 'x', 'Test Owner' FROM company;
    UPDATE owner_bank_accounts SET status = 'VERIFIED', verification_method = 'DOCUMENT', verified_by = ${STAFF}, decided_at = now()
      WHERE owner_id = (SELECT o.id FROM owners o JOIN users u ON u.id = o.user_id WHERE u.phone = '${phone}');
    INSERT INTO cs_owner_profiles (owner_id, status, decided_by, decided_at)
      SELECT o.id, 'VERIFIED', ${STAFF}, now() FROM owners o JOIN users u ON u.id = o.user_id WHERE u.phone = '${phone}';
    INSERT INTO cs_vehicle_approvals (vehicle_id, owner_id, status, max_shared_seats, decided_by, decided_at)
      SELECT id, owner_id, 'VERIFIED', 3, ${STAFF}, now() FROM vehicles WHERE registration_number = '${plate}'`);
  return plate;
}

const close = () => {
  query(`INSERT INTO cs_openings (open, changed_by) VALUES (false, ${STAFF});
    UPDATE cs_approvals SET ended_at = now(), ended_by = ${STAFF}, end_reason = 'End of the test' WHERE ended_at IS NULL`);
};
const open = () => {
  query(`INSERT INTO cs_approvals (kind, approved_by, document, valid_from, valid_until, recorded_by)
      SELECT kind, 'End-to-end test', 'Not a real document', current_date - 1, current_date + 90, ${STAFF} FROM unnest(ARRAY['LEGAL','INSURANCE']) kind;
    INSERT INTO cs_openings (open, changed_by) VALUES (true, ${STAFF})`);
};
test.afterEach(close);

async function place(page: Page, label: string, name: string) {
  await page.getByLabel(label, { exact: true }).last().fill(name);
  await page.getByRole("option", { name }).first().click();
}

test("an owner prepares trips while Car Sharing is closed and sells them when it opens", async ({ page, browser }) => {
  test.setTimeout(120_000);
  const phone = await loginWithSms(page, PASSENGER);
  const plate = readyCar(phone);
  await page.goto(`${PASSENGER}/share-your-car/trips`);
  await expect(page.getByText("Car Sharing is not open yet.", { exact: false })).toBeVisible();

  // A trip with a way back and a stop
  await page.getByRole("link", { name: "Create a trip" }).click();
  await page.getByRole("button", { name: "Publish trip" }).click();
  await expect(page.getByText("Something is still missing.", { exact: false })).toBeVisible();
  await place(page, "From", "Colombo");
  await place(page, "To", "Jaffna");
  await page.getByRole("radio", { name: "With a return trip" }).check();
  await page.getByLabel("Date", { exact: true }).fill(day(5));
  await page.getByLabel("Leaves at", { exact: true }).fill("07:00");
  await expect(page.getByText("km by road", { exact: false })).toBeVisible();
  await page.getByLabel("Return date").fill(day(7));
  await page.getByLabel("Return leaves at").fill("15:00");
  await page.getByRole("button", { name: "Add a stop" }).click();
  await place(page, "Place", "Vavuniya");
  await page.getByLabel("Time", { exact: true }).fill("11:30");
  await page.getByRole("radio", { name: plate }).check();
  await page.getByLabel("Seats you offer").fill("4");
  await expect(page.getByText("Enter a number from 1 to 3.")).toBeVisible();
  await page.getByLabel("Seats you offer").fill("3");
  await page.getByRole("checkbox", { name: "No smoking" }).check();
  await page.getByLabel("Price for a seat, LKR").fill("4,500");
  await expect(page.getByText("LKR 12,150")).toBeVisible();
  await page.getByRole("button", { name: "Publish trip" }).click();

  // Both are saved, and the page says why passengers cannot see them
  await expect(page.getByRole("heading", { name: "Trips with my car" })).toBeVisible();
  await expect(page.getByText("Car Sharing is not open for this day yet.")).toHaveCount(2);
  const visitor = await (await browser.newContext()).newPage();
  await visitor.goto(`${PASSENGER}/cars`);
  await expect(visitor.getByRole("heading", { name: "Car Sharing opens soon" })).toBeVisible();
  await visitor.goto(PASSENGER);
  await visitor.getByRole("button", { name: "Car Sharing" }).click();
  await expect(visitor.getByText("Car Sharing opens soon.")).toBeVisible();

  open();
  await page.getByRole("link", { name: "Colombo to Jaffna" }).click();
  await page.getByRole("button", { name: "Publish trip" }).click();
  await expect(page.getByText("Published", { exact: true })).toBeVisible();
  const trip = page.url().split("/").at(-1);

  // The owner offers fewer seats for less
  await page.getByLabel("Up to 3").fill("2");
  await page.getByRole("button", { name: "Change the seats" }).click();
  await expect(page.getByRole("button", { name: "Change the seats" })).toBeDisabled();
  await page.getByLabel("Price for a seat, LKR").fill("4200");
  await page.getByRole("button", { name: "Change the price" }).click();
  await expect(page.getByRole("heading", { name: "Your price for each seat: LKR 4,200" })).toBeVisible();

  // A visitor finds it without an account, and sees neither the plate nor the phone
  await visitor.reload();
  await visitor.getByRole("button", { name: "Car Sharing" }).click();
  await place(visitor, "From", "Vavuniya");
  await place(visitor, "To", "Jaffna");
  await visitor.getByLabel("Date").fill(day(5));
  await visitor.getByLabel("Passengers").fill("2");
  await visitor.getByRole("button", { name: "Find a car" }).click();
  const offer = visitor.locator(`a[href*="${trip}"]`);
  await expect(offer).toContainText("LKR 4,200");
  await expect(offer).toContainText("2 of 2 seats left");
  const results = visitor.url();
  await offer.click();
  await expect(visitor.getByText("This is a private car, not a taxi.", { exact: false })).toBeVisible();
  await expect(visitor.locator("main")).not.toContainText(plate);
  await expect(visitor.locator("main")).not.toContainText(phone);
  await expectToFitAPhone(visitor, PASSENGER, ["/cars", new URL(results).pathname + new URL(results).search, `/cars/${trip}`]);
  await visitor.context().close();

  // Off sale, changed and on sale again
  await page.getByRole("button", { name: "Take off sale and change" }).click();
  await expect(page.getByLabel("Leaves at", { exact: true })).toHaveValue("07:00");
  await page.getByLabel("Leaves at", { exact: true }).fill("06:30");
  await page.getByRole("button", { name: "Publish trip" }).click();
  await expect(page.getByText("Published", { exact: true })).toBeVisible();
  await expect(page.getByText("6:30", { exact: false }).first()).toBeVisible();

  // Every day of the week, but not on top of the trips that are there already
  await page.goto(`${PASSENGER}/share-your-car/trips/new`);
  await place(page, "From", "Colombo");
  await place(page, "To", "Jaffna");
  await page.getByRole("radio", { name: "Every week" }).check();
  await page.getByRole("button", { name: "Mon to Fri" }).click();
  await page.getByRole("button", { name: "Sat", exact: true }).click();
  await page.getByRole("button", { name: "Sun", exact: true }).click();
  await page.getByLabel("First day").fill(day(4));
  await page.getByLabel("Last day", { exact: false }).fill(day(6));
  await page.getByLabel("Leaves at", { exact: true }).fill("07:00");
  await page.getByRole("radio", { name: plate }).check();
  await page.getByLabel("Price for a seat, LKR").fill("4000");
  await page.getByRole("button", { name: "Publish trip" }).click();
  await expect(page.getByRole("heading", { name: "Next days" })).toBeVisible();
  await expect(page.getByText("Published", { exact: true })).toHaveCount(2);
  await expect(page.getByText("You or this car have another trip at that time.")).toHaveCount(1);
  const weekly = new URL(page.url()).pathname;
  await page.getByRole("listitem").filter({ hasText: "Published" }).first().getByRole("link").click();
  await page.getByRole("button", { name: "Skip this day" }).click();
  await page.getByRole("button", { name: "Yes" }).click();
  await expect(page.getByText("You skip this day")).toBeVisible();
  await expectToFitAPhone(page, PASSENGER, ["/share-your-car/trips", "/share-your-car/trips/new", `/share-your-car/trips/${trip}`, weekly]);
  await page.goto(PASSENGER + weekly);
  await page.getByRole("button", { name: "End the weekly trip" }).click();
  await page.getByRole("button", { name: "Yes" }).click();
  await expect(page.getByRole("heading", { name: "Trips with my car" })).toBeVisible();
  await expect(page.getByRole("heading", { name: "Weekly trips" })).toHaveCount(0);
  expect(query(`SELECT count(*) FROM occupancies o JOIN vehicles v ON v.id = o.resource_id WHERE v.registration_number = '${plate}'`)).toBe("1");
});
