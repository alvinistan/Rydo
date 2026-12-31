import { parseMobileNumber } from "@marketplace/shared-types";
import { QueryClient, QueryClientProvider, useQuery } from "@tanstack/react-query";
import { act, render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { I18nextProvider } from "react-i18next";
import { createMemoryRouter } from "react-router";
import { RouterProvider } from "react-router/dom";
import { beforeEach, describe, expect, it, vi } from "vitest";
import { appRoutes, type WebApp } from "../src/app";
import { logout, startSession } from "../src/session";
import { changeLanguage, i18n, initialLanguage, startI18n } from "../src/i18n";

const app: WebApp = {
  id: "PASSENGER_WEB",
  name: "appPassenger",
  welcome: "passengerWelcome",
  navigation: [],
  alerts: { audience: ["PASSENGER"], open: ({ link, linkId }) => (link === "BOOKING" ? `/bookings/${linkId}` : undefined) },
  routes: [
    {
      path: "/crash",
      loader: () => {
        throw new Error("crash");
      },
      element: <p />,
    },
    { path: "/offer", element: <Offer /> },
  ],
};

/** A page everybody may see, with data that is still on its way when the session is known. */
function Offer() {
  const { data } = useQuery({ queryKey: ["offer"], queryFn: ({ signal }) => slowOffer(signal) });
  return <h1>{data ?? "Loading"}</h1>;
}

const slowOffer = (signal: AbortSignal) =>
  new Promise<string>((resolve, reject) => {
    const timer = setTimeout(() => resolve("Offer 1"), 50);
    signal.addEventListener("abort", () => {
      clearTimeout(timer);
      reject(new Error("aborted"));
    });
  });

let backendUp: boolean;
let answer: (path: string, request: Request) => Response | undefined | Promise<Response | undefined>;

function open(path = "/") {
  const client = new QueryClient({ defaultOptions: { queries: { retry: false } } });
  render(
    <I18nextProvider i18n={i18n}>
      <QueryClientProvider client={client}>
        <RouterProvider router={createMemoryRouter(appRoutes(app), { initialEntries: [path] })} />
      </QueryClientProvider>
    </I18nextProvider>,
  );
}

beforeEach(async () => {
  backendUp = true;
  answer = () => undefined;
  vi.stubGlobal(
    "fetch",
    vi.fn(async (input: Request | string) => {
      if (!backendUp) throw new TypeError("Failed to fetch");
      const url = typeof input === "string" ? input : input.url;
      if (typeof input !== "string") {
        const own = await answer(new URL(url).pathname.replace("/api/v1", ""), input);
        if (own) return own;
      }
      return Response.json(
        url.includes("/config")
          ? { brandName: "Test Brand", languages: ["en", "ta", "si"], currency: "LKR", timeZone: "Asia/Colombo" }
          : { status: "UP" },
      );
    }),
  );
  await startI18n();
  await changeLanguage("en");
});

describe("web app", () => {
  it("takes the brand from the backend and shows that it is connected", async () => {
    open();
    expect(await screen.findByText("Connected")).toBeTruthy();
    expect(await screen.findByText("Test Brand")).toBeTruthy();
    expect(document.title).toBe("Test Brand · Passenger");
  });

  it("says so when the backend is away, and recovers on retry", async () => {
    backendUp = false;
    open();
    const retry = await screen.findByRole("button", { name: "Try again" });
    backendUp = true;
    await userEvent.click(retry);
    expect(await screen.findByText("Connected")).toBeTruthy();
  });

  it("changes and remembers the language", async () => {
    open();
    await userEvent.selectOptions(screen.getByLabelText("Language"), "ta");
    expect(await screen.findByText("முகப்பு")).toBeTruthy();
    expect(document.documentElement.lang).toBe("ta");
    expect(localStorage.getItem("language")).toBe("ta");
  });

  it("shows a page for unknown addresses", async () => {
    open("/nowhere");
    expect(await screen.findByRole("heading", { name: "Page not found" })).toBeTruthy();
  });

  it("shows an error page when a page crashes", async () => {
    vi.spyOn(console, "error").mockImplementation(() => {});
    open("/crash");
    expect(await screen.findByRole("heading", { name: "Something went wrong" })).toBeTruthy();
  });
});

describe("login", () => {
  const problem = (status: number, code: string) => Response.json({ code }, { status });
  let sent: { path: string; body: unknown; app: string | null }[];
  let valid: string;

  beforeEach(async () => {
    sent = [];
    valid = "token-1";
    let refreshes = 0;
    answer = async (path, request) => {
      if (path === "/auth/refresh") {
        refreshes += 1;
        return refreshes === 1 ? problem(401, "SESSION_ENDED") : Response.json({ next: "DONE", accessToken: valid });
      }
      if (path.startsWith("/auth/")) {
        const text = await request.clone().text();
        const body = text ? JSON.parse(text) : undefined;
        sent.push({ path, body, app: request.headers.get("X-App") });
        if (path === "/auth/otp/request") return Response.json({ resendAfterSeconds: 60, validForSeconds: 300 }, { status: 202 });
        if (path === "/auth/otp/verify") {
          return body.code === "123456" ? Response.json({ next: "DONE", accessToken: valid }) : problem(401, "CODE_WRONG");
        }
        return new Response(null, { status: 204 });
      }
      if (path === "/me") {
        if (request.headers.get("Authorization") !== `Bearer ${valid}`) return problem(401, "UNAUTHENTICATED");
        return Response.json({ id: "u1", phone: "+94771234567", fullName: "Kavitha", locale: "ta", roles: ["PASSENGER"] });
      }
      return undefined;
    };
    await startSession("PASSENGER_WEB");
  });

  async function logIn(code = "123456") {
    await userEvent.click(await screen.findByRole("link", { name: "Sign in or register" }));
    await userEvent.type(screen.getByLabelText("Mobile number"), "077 123-4567");
    await userEvent.click(screen.getByRole("button", { name: "Send code" }));
    await userEvent.type(await screen.findByLabelText("6-digit code"), code);
    await userEvent.click(screen.getByRole("button", { name: "Confirm" }));
  }

  it("logs in with a code and signs out again", async () => {
    open();
    await logIn();
    await userEvent.click(await screen.findByRole("link", { name: "My account" }));
    expect((await screen.findByLabelText<HTMLInputElement>("Your name")).value).toBe("Kavitha");
    await userEvent.click(screen.getByRole("button", { name: "Sign out" }));
    expect(await screen.findByRole("link", { name: "Sign in or register" })).toBeTruthy();
    expect(sent).toEqual([
      { path: "/auth/otp/request", body: { phone: "+94771234567", locale: "en" }, app: null },
      { path: "/auth/otp/verify", body: { phone: "+94771234567", code: "123456", locale: "en" }, app: "PASSENGER_WEB" },
      { path: "/auth/logout", body: undefined, app: "PASSENGER_WEB" },
    ]);
  });

  it("counts the notifications, marks them as seen and links to what they are about", async () => {
    const createdAt = new Date(Date.now() - 5 * 60_000).toISOString();
    const alerts = [
      { id: "n1", audience: "PASSENGER", code: "MOVED", title: "New van", text: "Jana Travels takes you", link: "BOOKING", linkId: "b1", read: false, createdAt },
      { id: "n2", audience: "PASSENGER", code: "NOT_KNOWN_YET", title: "Something", text: "Without a page", read: true, createdAt },
    ];
    const seen: unknown[] = [];
    const login = answer;
    answer = async (path, request) => {
      if (path === "/notifications/unread") return Response.json({ count: seen.length ? 0 : 1 });
      if (path === "/notifications/read") {
        seen.push(await request.clone().json());
        return new Response(null, { status: 204 });
      }
      return path === "/notifications" ? Response.json(alerts) : login(path, request);
    };
    open();
    await logIn();
    await userEvent.click(await screen.findByRole("link", { name: "Notifications, 1 new" }));
    expect((await screen.findByRole("link", { name: /New van/ })).getAttribute("href")).toBe("/bookings/b1");
    expect(screen.queryByRole("link", { name: /Something/ })).toBeNull();
    expect(screen.getAllByText("5 min")).toHaveLength(2);
    expect(screen.getAllByText("New")).toHaveLength(1);
    expect(await screen.findByRole("link", { name: "Notifications" })).toBeTruthy();
    expect(seen).toEqual([{ audiences: ["PASSENGER"], until: createdAt }]);
  });

  it("loads an open page for a visitor who is not logged in", async () => {
    answer = (path) => (path === "/auth/refresh" ? problem(401, "SESSION_ENDED") : undefined);
    const known = startSession("PASSENGER_WEB");
    open("/offer");
    await known;
    expect(await screen.findByRole("link", { name: "Sign in or register" })).toBeTruthy();
    expect(await screen.findByText("Offer 1")).toBeTruthy();
  });

  it("loads an open page again when the session ends on it", async () => {
    await startSession("PASSENGER_WEB");
    open("/offer");
    expect(await screen.findByRole("link", { name: "My account" })).toBeTruthy();
    expect(await screen.findByText("Offer 1")).toBeTruthy();
    await act(logout);
    expect(await screen.findByRole("link", { name: "Sign in or register" })).toBeTruthy();
    expect(await screen.findByText("Offer 1")).toBeTruthy();
  });

  it("gets a new token when the old one has run out", async () => {
    open();
    await logIn();
    await screen.findByRole("link", { name: "My account" });
    valid = "token-2";
    await userEvent.click(screen.getByRole("link", { name: "My account" }));
    expect(await screen.findByText("+94771234567")).toBeTruthy();
  });

  it("explains a wrong number and a wrong code", async () => {
    open("/login");
    await userEvent.type(screen.getByLabelText("Mobile number"), "0112345678");
    await userEvent.click(screen.getByRole("button", { name: "Send code" }));
    expect((await screen.findByRole("alert")).textContent).toContain("077 123 4567");
    expect(sent).toEqual([]);
    await userEvent.clear(screen.getByLabelText("Mobile number"));
    await logIn("999999");
    expect((await screen.findByRole("alert")).textContent).toBe("The code is wrong or too old.");
  });
});

describe("parseMobileNumber", () => {
  it.each([
    ["077 123 4567", "+94771234567"],
    ["771234567", "+94771234567"],
    ["+94 (77) 123-4567", "+94771234567"],
    ["0094771234567", "+94771234567"],
    ["0112345678", undefined],
    ["07712345", undefined],
  ])("%s gives %s", (text, expected) => {
    expect(parseMobileNumber(text)).toBe(expected);
  });
});

describe("initialLanguage", () => {
  it.each([
    ["si", ["en-US"], "si"],
    [null, ["fr-FR", "ta-LK"], "ta"],
    ["xx", ["de"], "en"],
  ] as const)("saved %s with browser %s gives %s", (saved, preferred, expected) => {
    expect(initialLanguage(saved, preferred)).toBe(expected);
  });
});
