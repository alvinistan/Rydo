import { appRoutes, changeLanguage, i18n, startI18n, startSession } from "@marketplace/web-core";
import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { render, screen, within } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { I18nextProvider } from "react-i18next";
import { createMemoryRouter } from "react-router";
import { RouterProvider } from "react-router/dom";
import { beforeEach, describe, expect, it, vi } from "vitest";
import { adminApp } from "../src/app";
import type { Rule } from "../src/rules/rules";

const current = (key: string, value: Rule["value"]): Rule => ({ id: key, key, value, status: "CURRENT", startsAt: "2026-12-30T00:00:00Z" });
const rules: Rule[] = [
  current("COMMISSION", { percent: 10 }),
  current("CANCELLATION", { steps: [{ hoursBefore: 72, percent: 100 }, { hoursBefore: 48, percent: 80 }, { hoursBefore: 12, percent: 70 }, { hoursBefore: 0, percent: 50 }] }),
  current("PAYOUT", { frequency: "WEEKLY", weekday: 5, minimumAmount: 0, hoursAfterTrip: 0, automatic: true }),
  current("CASH_PAYMENT", { enabled: false }),
  current("EXTRA_CHARGES", { enabled: false, limits: { WAITING: 1500, TOLL: 2000 } }),
  current("TRANSFER_DEADLINE", { hoursBeforeDeparture: 6 }),
  current("TRANSFER_DIFFERENCE", { method: "SHARE", platformPercent: 100, firstCompanyPercent: 0 }),
  current("TRANSFER_REFUSAL", { allowed: true, refundPercent: 100, offerOtherTrip: true, answerUntilHours: 3, withoutAnswer: "ACCEPT" }),
  ...Object.entries({
    CS_SEAT_PRICE: {},
    CS_PASSENGER_FEE: { amount: 0 },
    CS_SEAT_HOLD: { minutes: 8 },
    CS_DETOUR: { maxKm: 20 },
  }).map(([key, value]): Rule => ({ ...current(key, value), productType: "CAR_SHARING" })),
  { ...current("COMMISSION", { percent: 12 }), id: "plan", productType: "PRIVATE_HIRE", status: "PLANNED", startsAt: "2027-01-10T18:30:00Z", changedBy: "Admin One" },
];

let sent: { method: string; path: string; body?: Record<string, unknown> }[];
let session: "in" | "out";

beforeEach(async () => {
  sent = [];
  session = "in";
  vi.stubGlobal(
    "fetch",
    vi.fn(async (request: Request) => {
      const path = new URL(request.url).pathname.replace("/api/v1", "");
      if (path === "/config") return Response.json({ brandName: "Test Brand", timeZone: "Asia/Colombo" });
      if (path === "/auth/refresh") {
        return session === "in" ? Response.json({ next: "DONE", accessToken: "t" }) : Response.json({ code: "SESSION_ENDED" }, { status: 401 });
      }
      const text = await request.clone().text();
      const body = text ? JSON.parse(text) : undefined;
      if (request.method !== "GET") sent.push({ method: request.method, path, ...(body ? { body } : {}) });
      if (path === "/auth/login") {
        if (body.password !== "right") return Response.json({ code: "LOGIN_WRONG" }, { status: 401 });
        return Response.json(
          body.code ? { next: "DONE", accessToken: "t" } : { next: "SET_UP_AUTHENTICATOR", setupSecret: "ABCD", setupUri: "otpauth://totp/x?secret=ABCD" },
        );
      }
      if (path === "/admin/owners") return Response.json([{ id: "n1", displayName: "Nila Travels", status: "VERIFIED" }]);
      return request.method === "DELETE" ? new Response(null, { status: 204 }) : Response.json(rules);
    }),
  );
  await startI18n();
  await changeLanguage("en");
});

async function open(path: string) {
  await startSession("ADMIN_WEB");
  render(
    <I18nextProvider i18n={i18n}>
      <QueryClientProvider client={new QueryClient()}>
        <RouterProvider router={createMemoryRouter(appRoutes(adminApp), { initialEntries: [path] })} />
      </QueryClientProvider>
    </I18nextProvider>,
  );
  return userEvent.setup();
}

describe("business rules", () => {
  it("sends only what was changed, with its start and service", async () => {
    const user = await open("/business-rules");
    const save = await screen.findByRole<HTMLButtonElement>("button", { name: "Save changes" });
    expect(save.disabled).toBe(true);
    const percent = screen.getByLabelText("Commission, percent");
    await user.clear(percent);
    expect(save.disabled).toBe(true);
    await user.type(percent, "12.5");
    await user.click(screen.getByLabelText("Passengers can pay cash to the driver"));
    expect(within(screen.getByTestId("changes")).getByText("12.5%")).toBeTruthy();
    const start = screen.getByLabelText("Start on");
    await user.clear(start);
    await user.type(start, "2030-01-11");
    await user.click(save);
    expect(await screen.findByText("Saved")).toBeTruthy();
    expect(sent).toEqual([
      {
        method: "POST",
        path: "/admin/business-rules",
        body: {
          scope: "EVERYONE",
          startsOn: "2030-01-11",
          changes: [
            { key: "COMMISSION", value: { percent: 12.5 } },
            { key: "CASH_PAYMENT", value: { enabled: true } },
          ],
        },
      },
    ]);
  });

  it("changes the steps of the refund and refuses steps in the wrong order", async () => {
    const user = await open("/business-rules");
    const save = await screen.findByRole<HTMLButtonElement>("button", { name: "Save changes" });
    await user.click(screen.getByRole("button", { name: "Remove step 2" }));
    expect(within(screen.getByTestId("changes")).getByText("72 h: 100%, 12 h: 70%, 0 h: 50%")).toBeTruthy();
    await user.click(screen.getByRole("button", { name: "Add a step" }));
    expect(screen.getByText(/Each step needs fewer hours/)).toBeTruthy();
    expect(save.disabled).toBe(true);
    await user.type(screen.getAllByLabelText("Hours before departure, at least")[2]!, "6");
    await user.type(screen.getAllByLabelText("Refund, percent")[2]!, "60");
    await user.click(save);
    await screen.findByText("Saved");
    const steps = [[72, 100], [12, 70], [6, 60], [0, 50]].map(([hoursBefore, percent]) => ({ hoursBefore, percent }));
    expect(sent[0]?.body).toMatchObject({ changes: [{ key: "CANCELLATION", value: { steps } }] });
  });

  it("offers for one service only the rules that can differ there", async () => {
    const user = await open("/business-rules");
    await user.selectOptions(await screen.findByLabelText("Who is it for?"), "Full Van Hire");
    expect(screen.getByLabelText("Commission, percent")).toBeTruthy();
    expect(screen.queryByLabelText("How often")).toBeNull();
    expect(screen.queryByLabelText("Who gets it?")).toBeNull();
  });

  it("lets owners decide the seat price until an admin sets a limit", async () => {
    const user = await open("/business-rules?for=CAR_SHARING");
    const highest = await screen.findByLabelText<HTMLInputElement>("Highest price for a seat, LKR");
    expect(highest.value).toBe("");
    expect(screen.queryByLabelText("Passengers can pay cash to the driver")).toBeNull();
    expect(screen.queryByLabelText("Who gets it?")).toBeNull();
    const save = screen.getByRole<HTMLButtonElement>("button", { name: "Save changes" });

    await user.type(screen.getByLabelText("Lowest price for a seat, LKR"), "900");
    await user.type(highest, "800");
    expect(save.disabled).toBe(true);
    await user.clear(highest);
    expect(within(screen.getByTestId("changes")).getByText("From LKR 900")).toBeTruthy();
    expect(screen.queryByText(/offer|negotiat/i)).toBeNull();
    await user.click(save);
    await screen.findByText("Saved");
    expect(sent[0]?.body).toMatchObject({
      scope: "CAR_SHARING",
      changes: [
        { key: "CS_SEAT_PRICE", value: { minimum: 900 } },
      ],
    });
  });

  it("shows the history and cancels a plan", async () => {
    const user = await open("/business-rules/history");
    const plan = await screen.findByRole("row", { name: /Admin One/ });
    expect(plan.textContent).toContain("Jan 11, 2027");
    expect(screen.getByText("Every week, Friday, Automatic")).toBeTruthy();
    expect(screen.getByText("No limits, owners decide")).toBeTruthy();
    expect(screen.getAllByRole("button", { name: /Cancel plan|End now/ })).toHaveLength(1);
    await user.click(within(plan).getByRole("button"));
    expect(sent).toEqual([{ method: "DELETE", path: "/admin/business-rules/plan" }]);
  });

  it("gives who is moved time to answer", async () => {
    await open("/business-rules");
    const answer = await screen.findByLabelText("Answer until this many hours before departure");
    await userEvent.clear(answer);
    await userEvent.type(answer, "6");
    screen.getByText(/Passengers need time to answer/);
    expect(screen.getByRole<HTMLButtonElement>("button", { name: "Save changes" }).disabled).toBe(true);
  });

  it("switches extra charges on with a limit for each kind", async () => {
    await open("/extra-charges");
    await screen.findByText("Now: Off");
    const on = screen.getByRole<HTMLInputElement>("switch");
    expect(on.checked).toBe(false);
    await userEvent.click(on);
    await userEvent.click(screen.getByLabelText("Toll"));
    await userEvent.click(screen.getByLabelText("Night charge"));
    const save = screen.getByRole<HTMLButtonElement>("button", { name: "Save changes" });
    expect(save.disabled).toBe(true);
    await userEvent.type(screen.getByLabelText("Night charge: at most, LKR"), "1,200");
    await userEvent.click(save);
    expect(sent.at(-1)?.body).toMatchObject({ scope: "EVERYONE", changes: [{ key: "EXTRA_CHARGES", value: { enabled: true, limits: { WAITING: 1500, NIGHT: 1200 } } }] });
  });
});

describe("staff login", () => {
  it("stands in front of every page and sets up the authenticator the first time", async () => {
    session = "out";
    const user = await open("/business-rules");
    expect(await screen.findByRole("heading", { name: "Sign in for staff" })).toBeTruthy();
    expect(screen.queryByRole("navigation")).toBeNull();
    await user.type(screen.getByLabelText("Email"), "a@b.lk");
    await user.type(screen.getByLabelText("Password"), "wrong");
    await user.click(screen.getByRole("button", { name: "Next" }));
    expect((await screen.findByRole("alert")).textContent).toBe("The email or the password is wrong.");
    await user.clear(screen.getByLabelText("Password"));
    await user.type(screen.getByLabelText("Password"), "right");
    await user.click(screen.getByRole("button", { name: "Next" }));
    expect((await screen.findByTestId("setup-key")).textContent).toBe("ABCD");
    await user.type(screen.getByLabelText("6-digit code"), "123456");
    await user.click(screen.getByRole("button", { name: "Sign in" }));
    expect(await screen.findByRole("heading", { name: "Business rules" })).toBeTruthy();
  });

  it("sets a rule for one company, starting from what applies there", async () => {
    rules.push({ ...current("CASH_PAYMENT", { enabled: true }), id: "own", ownerId: "n1", ownerName: "Nila Travels" });
    const user = await open("/business-rules");
    await user.selectOptions(await screen.findByLabelText("Company"), "Nila Travels");
    await screen.findByRole("heading", { name: "Business rules for Nila Travels" });
    const percent = screen.getByLabelText<HTMLInputElement>("Commission, percent");
    expect(percent.value).toBe("10");
    await user.clear(percent);
    await user.type(percent, "7");
    await user.click(screen.getByRole("button", { name: "Save changes" }));
    rules.pop();
    expect(sent[0]?.body).toMatchObject({ scope: "EVERYONE", ownerId: "n1", changes: [{ key: "COMMISSION", value: { percent: 7 } }] });
  });
});
