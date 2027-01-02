import { execFileSync } from "node:child_process";
import { createHmac } from "node:crypto";
import { readFileSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { expect, type Page } from "@playwright/test";

const ADMIN = { email: "e2e-staff@example.test", password: "only-for-end-to-end-tests" };
const SMS_FILE = join(tmpdir(), "marketplace-e2e-sms.log");

/** Only for tests. The backend starts with these. */
export const backendSettings = {
  APP_ENV: "test",
  TOKEN_SECRET: "end-to-end-test-secret-32-characters",
  DATA_KEY: "end-to-end-test-data-key-32-characters",
  FIRST_ADMIN_EMAIL: ADMIN.email,
  FIRST_ADMIN_PASSWORD: ADMIN.password,
  SMS_PROVIDER: "file",
  PAYMENT_PROVIDER: "sandbox",
  TRANSFERS_ENABLED: "true",
  PAYOUT_HOUR: "0",
  PAYOUT_CHECK: "PT2S",
  EMERGENCY_CHECK: "PT1S",
  SMS_FILE,
  FILES_DIRECTORY: join(tmpdir(), "marketplace-e2e-files"),
};

export function query(sql: string) {
  const url = new URL((process.env.DATABASE_URL ?? "jdbc:postgresql://localhost:5432/marketplace").replace(/^jdbc:/, ""));
  url.username = process.env.DATABASE_USER ?? "marketplace";
  url.password = process.env.DATABASE_PASSWORD ?? "marketplace";
  return execFileSync("psql", [url.href, "-qAtv", "ON_ERROR_STOP=1", "-c", sql], { encoding: "utf8" }).trim();
}

/** As if the time of the automatic release had come. */
export function release(trip: string, column: "trip_id" | "cs_trip_id" = "trip_id") {
  query(`INSERT INTO passenger_releases (${column}, method, scheduled_for) VALUES ('${trip}', 'AUTOMATIC', now())`);
}

/** Logs in like a new member of staff: password, setting up the authenticator app, code. Returns the key of the app. */
export async function loginAsAdmin(page: Page) {
  query(`DELETE FROM second_factors WHERE user_id = (SELECT id FROM users WHERE email = '${ADMIN.email}'); DELETE FROM rate_limits`);
  await page.goto("http://localhost:5175");
  return loginStaff(page, ADMIN.email, ADMIN.password);
}

/** The next code of the admin, as if half a minute had gone by since the last one. */
export function nextAdminCode(key: string) {
  query(`UPDATE second_factors SET last_used_step = 0 WHERE user_id = (SELECT id FROM users WHERE email = '${ADMIN.email}')`);
  return authenticatorCode(key);
}

/** The first login of somebody, on the page that is open. */
export async function loginStaff(page: Page, email: string, password: string) {
  await page.getByLabel("Email").fill(email);
  await page.getByLabel("Password").fill(password);
  await page.getByRole("button", { name: "Next" }).click();
  const key = (await page.getByTestId("setup-key").textContent()) ?? "";
  await page.getByLabel("6-digit code").fill(authenticatorCode(key));
  await page.getByRole("button", { name: "Sign in" }).click();
  await expect(page.getByRole("link", { name: "My account" })).toBeVisible();
  return key;
}

/** Logs in with a new number each time and returns it. Without an address, on the login page that is open. */
export async function loginWithSms(page: Page, address?: string, phone?: string) {
  query("DELETE FROM rate_limits");
  rmSync(SMS_FILE, { force: true });
  const digits = phone?.slice(3) ?? `7${String(Date.now()).slice(-8)}`;
  if (address) {
    await page.goto(address);
    await page.getByRole("link", { name: "Sign in or register" }).click();
  }
  await page.getByLabel("Mobile number").fill(`0${digits}`);
  await page.getByRole("button", { name: "Send code" }).click();
  await expect(page.getByRole("heading", { name: "Enter the code" })).toBeVisible();
  const code = /\t(\d{6}) is your login code/.exec(readFileSync(SMS_FILE, "utf8"))?.[1];
  await page.getByLabel("6-digit code").fill(code ?? "");
  await page.getByRole("button", { name: "Confirm" }).click();
  await expect(page.getByRole("link", { name: "My account" })).toBeVisible();
  return `+94${digits}`;
}

function authenticatorCode(key: string) {
  const bits = [...key].map((c) => "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567".indexOf(c).toString(2).padStart(5, "0")).join("");
  const secret = Buffer.from((bits.match(/.{8}/g) ?? []).map((byte) => Number.parseInt(byte, 2)));
  const step = Buffer.alloc(8);
  step.writeBigUInt64BE(BigInt(Math.floor(Date.now() / 30_000)));
  const hash = createHmac("sha1", secret).update(step).digest();
  const number = hash.readUInt32BE((hash[19] ?? 0) & 15) & 0x7fffffff;
  return String(number % 1_000_000).padStart(6, "0");
}
