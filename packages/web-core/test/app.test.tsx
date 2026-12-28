import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { I18nextProvider } from "react-i18next";
import { createMemoryRouter } from "react-router";
import { RouterProvider } from "react-router/dom";
import { beforeEach, describe, expect, it, vi } from "vitest";
import { appRoutes, type WebApp } from "../src/app";
import { changeLanguage, i18n, initialLanguage, startI18n } from "../src/i18n";

const app: WebApp = {
  name: "appPassenger",
  welcome: "passengerWelcome",
  navigation: [],
  routes: [
    {
      path: "/crash",
      loader: () => {
        throw new Error("crash");
      },
      element: <p />,
    },
  ],
};

let backendUp: boolean;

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
  vi.stubGlobal(
    "fetch",
    vi.fn(async (input: Request | string) => {
      if (!backendUp) throw new TypeError("Failed to fetch");
      const url = typeof input === "string" ? input : input.url;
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

describe("initialLanguage", () => {
  it.each([
    ["si", ["en-US"], "si"],
    [null, ["fr-FR", "ta-LK"], "ta"],
    ["xx", ["de"], "en"],
  ] as const)("saved %s with browser %s gives %s", (saved, preferred, expected) => {
    expect(initialLanguage(saved, preferred)).toBe(expected);
  });
});
