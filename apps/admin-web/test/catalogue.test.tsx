import { appRoutes, changeLanguage, i18n, startI18n, startSession } from "@marketplace/web-core";
import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { render, screen, within } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { I18nextProvider } from "react-i18next";
import { createMemoryRouter } from "react-router";
import { RouterProvider } from "react-router/dom";
import { beforeAll, beforeEach, describe, expect, it, vi } from "vitest";
import { adminApp } from "../src/app";
import type { Catalogue } from "../src/catalogue/api";

const variant = {
  modelId: "m1",
  modelName: "Hiace KDH",
  brandName: "Toyota",
  name: "Standard",
  capacityStatus: "UNKNOWN",
  codeVerified: false,
  active: true,
} as const;

const catalogue: Catalogue = {
  brands: [
    { id: "b1", name: "Toyota", active: true },
    { id: "b2", name: "Suzuki", active: true },
  ],
  models: [
    { id: "m1", brandId: "b1", brandName: "Toyota", name: "Hiace KDH", aliases: ["KDH"], active: true },
    { id: "m2", brandId: "b2", brandName: "Suzuki", name: "Wagon R", aliases: [], active: true },
  ],
  variants: [
    { ...variant, id: "v1", modelCode: "KDH200" },
    { ...variant, id: "v2", modelCode: "KDH222" },
    { ...variant, id: "v3", modelCode: "MH55S", modelId: "m2", modelName: "Wagon R", brandName: "Suzuki", capacityStatus: "REQUIRES_VERIFICATION" },
  ],
  categories: [
    { id: "c1", code: "MINI_VAN", name: "Mini van", nameTa: "மினி வேன்", minPassengerSeats: 4, maxPassengerSeats: 5, sortOrder: 2, active: true },
  ],
  features: [{ id: "f1", code: "ABS", group: "SAFETY", name: "ABS brakes", valueType: "BOOLEAN", active: false }],
};

let answer: (request: Request) => Response | Promise<Response>;
let sent: { method: string; path: string; body: unknown }[];

function open(path = "/vehicle-catalogue") {
  const client = new QueryClient({ defaultOptions: { queries: { retry: false } } });
  render(
    <I18nextProvider i18n={i18n}>
      <QueryClientProvider client={client}>
        <RouterProvider router={createMemoryRouter(appRoutes(adminApp), { initialEntries: [path] })} />
      </QueryClientProvider>
    </I18nextProvider>,
  );
  return userEvent.setup();
}

beforeAll(() => {
  // jsdom does not open dialogs.
  HTMLDialogElement.prototype.showModal ??= function (this: HTMLDialogElement) {
    this.open = true;
  };
  HTMLDialogElement.prototype.close ??= function (this: HTMLDialogElement) {
    this.open = false;
    this.dispatchEvent(new Event("close"));
  };
});

beforeEach(async () => {
  sent = [];
  answer = () => Response.json(catalogue);
  vi.stubGlobal(
    "fetch",
    vi.fn(async (request: Request) => {
      const path = new URL(request.url).pathname;
      if (path.endsWith("/auth/refresh")) return Response.json({ next: "DONE", accessToken: "admin-token" });
      if (path.endsWith("/config")) return Response.json({ brandName: "Test Brand" });
      if (path.endsWith("/admin/help")) return Response.json([]);
      if (request.method !== "GET") {
        sent.push({ method: request.method, path, body: await request.clone().json() });
      }
      return answer(request);
    }),
  );
  await startI18n();
  await changeLanguage("en");
  await startSession("ADMIN_WEB");
});

describe("vehicle catalogue", () => {
  it("shows unknown seats as unknown and searches by code and brand", async () => {
    const user = open();
    expect(await screen.findByRole("heading", { name: "Toyota Hiace KDH" })).toBeTruthy();
    expect(screen.getAllByText("Unknown")).toHaveLength(2);
    expect(screen.getByText("To be checked")).toBeTruthy();

    await user.type(screen.getByLabelText("Search brand, model or code"), "kdh 222");
    expect(screen.getByText("KDH222")).toBeTruthy();
    expect(screen.queryByText("KDH200")).toBeNull();
    expect(screen.queryByRole("heading", { name: "Suzuki Wagon R" })).toBeNull();

    await user.selectOptions(screen.getByLabelText("Brand"), "Suzuki");
    expect(screen.getByText(/Nothing found/)).toBeTruthy();
  });

  it("asks for a source before it saves a seat number", async () => {
    const user = open();
    await user.click(await screen.findByRole("button", { name: "Edit: Toyota Hiace KDH KDH222 Standard" }));
    const dialog = within(screen.getByRole("dialog"));
    expect(dialog.queryByLabelText("Passenger seats, without the driver")).toBeNull();
    await user.selectOptions(dialog.getByLabelText("What is known about the seats"), "REFERENCE_ONLY");
    await user.type(dialog.getByLabelText("Passenger seats, without the driver"), "14");
    await user.click(dialog.getByRole("button", { name: "Save" }));
    expect(await dialog.findByText("Say where the seat number or the code comes from.")).toBeTruthy();
    expect(sent).toEqual([]);

    await user.type(dialog.getByLabelText("Source"), "Brochure");
    await user.click(dialog.getByRole("button", { name: "Save" }));
    expect(await screen.findByText("Saved")).toBeTruthy();
    expect(screen.queryByRole("dialog")).toBeNull();
    expect(sent).toEqual([
      {
        method: "PUT",
        path: "/api/v1/admin/vehicle-catalogue/variants/v2",
        body: {
          modelId: "m1", modelCode: "KDH222", name: "Standard", capacityStatus: "REFERENCE_ONLY", referencePassengerSeats: 14,
          codeVerified: false, sourceNote: "Brochure", active: true,
        },
      },
    ]);
  });

  it("adds a model with its other names, and keeps the dialog open when the server refuses", async () => {
    const user = open();
    await user.click(await screen.findByRole("button", { name: "Add a model" }));
    const dialog = within(screen.getByRole("dialog"));
    await user.click(dialog.getByRole("button", { name: "Save" }));
    expect(await dialog.findAllByText("Fill in this field.")).toHaveLength(2);

    answer = (request) =>
      request.method === "GET" ? Response.json(catalogue) : Response.json({ code: "CATALOGUE_DUPLICATE" }, { status: 409 });
    await user.selectOptions(dialog.getByLabelText("Brand"), "Toyota");
    await user.type(dialog.getByLabelText("Name"), "Noah");
    await user.type(dialog.getByLabelText("Other names people search for"), "Noa, Nova ,");
    await user.click(dialog.getByRole("button", { name: "Save" }));
    expect((await dialog.findByRole("alert")).textContent).toBe("The catalogue already has this entry.");
    expect(sent[0]?.body).toEqual({ brandId: "b1", name: "Noah", aliases: ["Noa", "Nova"], active: true });
  });

  it("shows categories in the chosen language and checks the seat range", async () => {
    const user = open("/vehicle-catalogue?part=categories");
    expect(await screen.findByText("Mini van")).toBeTruthy();
    await user.click(screen.getByRole("button", { name: "Add a category" }));
    const dialog = within(screen.getByRole("dialog"));
    await user.type(dialog.getByLabelText("Short code"), "BUS");
    await user.type(dialog.getByLabelText("Name"), "Bus");
    await user.type(dialog.getByLabelText("Fewest passenger seats"), "50");
    await user.type(dialog.getByLabelText("Most passenger seats"), "17");
    await user.click(dialog.getByRole("button", { name: "Save" }));
    expect(await dialog.findByText("The most seats cannot be fewer than the fewest.")).toBeTruthy();
    await user.click(dialog.getByRole("button", { name: "Cancel" }));

    await user.selectOptions(screen.getByLabelText("Language"), "ta");
    expect(await screen.findByText("மினி வேன்")).toBeTruthy();
  });

  it("changes a feature but not its code", async () => {
    const user = open("/vehicle-catalogue?part=features");
    await user.click(await screen.findByRole("button", { name: "Edit: ABS brakes" }));
    const dialog = within(screen.getByRole("dialog"));
    expect(dialog.getByLabelText<HTMLInputElement>("Short code").readOnly).toBe(true);
    await user.click(dialog.getByLabelText("In use"));
    await user.click(dialog.getByRole("button", { name: "Save" }));
    await screen.findByText("Saved");
    expect(sent[0]?.body).toEqual({ code: "ABS", group: "SAFETY", name: "ABS brakes", valueType: "BOOLEAN", active: true });
  });

  it("asks for an admin when the server refuses", async () => {
    answer = () => Response.json({ code: "FORBIDDEN" }, { status: 403 });
    open();
    expect(await screen.findByRole("heading", { name: "Only for admins" })).toBeTruthy();
  });
});
