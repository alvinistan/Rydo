import { defineConfig, devices } from "@playwright/test";
import { backendSettings } from "./e2e/people";

/** Runs the built web apps against the real backend, database included. Build both first. */
export default defineConfig({
  testDir: "e2e",
  forbidOnly: !!process.env.CI,
  retries: 0,
  // The tests share one admin and one set of business rules.
  workers: 1,
  reporter: process.env.CI ? [["list"], ["html", { open: "never" }]] : "list",
  use: {
    ...devices["Desktop Chrome"],
    locale: "en-US",
    trace: "retain-on-failure",
    // For machines that already have a browser, such as the cloud development environment.
    launchOptions: { executablePath: process.env.CHROMIUM_PATH || undefined },
  },
  webServer: [
    {
      command: "java -jar backend/van-marketplace-api/target/van-marketplace-api-0.1.0-SNAPSHOT.jar",
      url: "http://localhost:8080/actuator/health/readiness",
      env: { LANG: "C.UTF-8", BRAND_NAME: "வேன் Test Brand", ...backendSettings },
      timeout: 90_000,
    },
    ...["passenger", "owner", "admin"].map((app, i) => ({
      command: `pnpm --filter @marketplace/${app}-web preview`,
      url: `http://localhost:${5173 + i}`,
    })),
  ],
});
