import { appRoutes, changeLanguage, i18n, startI18n, startSession } from "@marketplace/web-core";
import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { fireEvent, render, screen, within } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { I18nextProvider } from "react-i18next";
import { createMemoryRouter } from "react-router";
import { RouterProvider } from "react-router/dom";
import { beforeAll, beforeEach, expect, it, vi } from "vitest";
import { adminApp } from "../src/app";
import type { Approval, Opening } from "../src/car-sharing/api";

const legal: Approval = {
  id: "a1",
  kind: "LEGAL",
  state: "VALID",
  approvedBy: "Test Lawyer",
  document: "Letter 1, blue folder",
  validFrom: "2030-01-10",
  validUntil: "2031-01-09",
  recordedAt: "2030-01-10T04:00:00Z",
};

const insurance: Approval = { ...legal, id: "a2", kind: "INSURANCE", approvedBy: "Test Insurance" };

let data: Opening;
let refusal: Response | undefined;
let sent: { path: string; body: unknown }[];

function open() {
  const client = new QueryClient({ defaultOptions: { queries: { retry: false } } });
  render(
    <I18nextProvider i18n={i18n}>
      <QueryClientProvider client={client}>
        <RouterProvider router={createMemoryRouter(appRoutes(adminApp), { initialEntries: ["/car-sharing/approvals"] })} />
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
  data = { open: false, approved: false, approvals: [] };
  refusal = undefined;
  sent = [];
  vi.stubGlobal(
    "fetch",
    vi.fn(async (request: Request) => {
      const path = new URL(request.url).pathname;
      if (path.endsWith("/auth/refresh")) return Response.json({ next: "DONE", accessToken: "admin-token" });
      if (path.endsWith("/config")) return Response.json({ brandName: "Test Brand" });
      if (path.endsWith("/admin/help")) return Response.json([]);
      if (request.method === "GET") return Response.json(data);
      sent.push({ path, body: await request.clone().json() });
      return refusal ?? Response.json(legal);
    }),
  );
  await startI18n();
  await changeLanguage("en");
  await startSession("ADMIN_WEB");
});

it("starts closed and cannot be opened without both approvals", async () => {
  open();
  expect(await screen.findByText("Closed")).toBeTruthy();
  expect(screen.getAllByText("None yet")).toHaveLength(2);
  expect(screen.getByText(/Record both approvals first/)).toBeTruthy();
  expect(screen.queryByRole("button", { name: "Open Car Sharing" })).toBeNull();
});

it("opens and closes with both approvals", async () => {
  data = { open: false, approved: true, approvals: [legal, insurance] };
  const user = open();
  await user.click(await screen.findByRole("button", { name: "Open Car Sharing" }));
  expect(sent).toEqual([{ path: "/api/v1/admin/car-sharing/opening", body: { open: true } }]);

  refusal = Response.json({ code: "APPROVALS_MISSING" }, { status: 409 });
  await user.click(screen.getByRole("button", { name: "Open Car Sharing" }));
  expect((await screen.findByRole("alert")).textContent).toContain("Record both approvals first.");
});

it("records an approval of the chosen kind", async () => {
  const user = open();
  await user.click(await screen.findByRole("button", { name: "Record an approval: Insurance approval" }));
  const dialog = within(screen.getByRole("dialog"));
  await user.click(dialog.getByRole("button", { name: "Save" }));
  expect(await dialog.findAllByText("Fill in this field.")).toHaveLength(3);

  await user.type(dialog.getByLabelText("Approval from"), "Test Insurance");
  await user.type(dialog.getByLabelText("Signed document"), "Letter 7");
  fireEvent.change(dialog.getByLabelText("Valid from"), { target: { value: "2099-02-01" } });
  fireEvent.change(dialog.getByLabelText("Valid until, the last day"), { target: { value: "2099-01-31" } });
  await user.click(dialog.getByRole("button", { name: "Save" }));
  expect(await dialog.findByText("Write a little more.")).toBeTruthy();
  await user.type(dialog.getByLabelText("Signed document"), ", blue folder");
  await user.click(dialog.getByRole("button", { name: "Save" }));
  expect(await dialog.findByText(/The last day cannot be before/)).toBeTruthy();
  expect(sent).toEqual([]);

  fireEvent.change(dialog.getByLabelText("Valid until, the last day"), { target: { value: "2099-12-31" } });
  await user.click(dialog.getByRole("button", { name: "Save" }));
  expect(await screen.findByText("Saved")).toBeTruthy();
  expect(screen.queryByRole("dialog")).toBeNull();
  expect(sent).toEqual([
    {
      path: "/api/v1/admin/car-sharing/approvals",
      body: {
        kind: "INSURANCE", approvedBy: "Test Insurance", document: "Letter 7, blue folder",
        validFrom: "2099-02-01", validUntil: "2099-12-31",
      },
    },
  ]);
});

it("shows what is valid and ends an approval only with a reason", async () => {
  data = { open: true, approved: true, approvals: [legal, insurance] };
  const user = open();
  expect(await screen.findByRole("button", { name: "Close Car Sharing" })).toBeTruthy();

  await user.click(screen.getByRole("button", { name: /^End now: .*Test Insurance$/ }));
  const dialog = within(screen.getByRole("dialog"));
  await user.click(dialog.getByRole("button", { name: "End now" }));
  expect(await dialog.findByText("Fill in this field.")).toBeTruthy();
  await user.type(dialog.getByLabelText("Reason"), "Policy cancelled");
  refusal = Response.json({ code: "APPROVAL_ALREADY_ENDED" }, { status: 409 });
  await user.click(dialog.getByRole("button", { name: "End now" }));
  expect((await dialog.findByRole("alert")).textContent).toBe("This approval has already ended.");
  expect(sent).toEqual([{ path: "/api/v1/admin/car-sharing/approvals/a2/end", body: { reason: "Policy cancelled" } }]);
});

it("keeps ended approvals in view, in the chosen language", async () => {
  data = { open: false, approved: false, approvals: [{ ...legal, state: "ENDED", endReason: "Withdrawn" }] };
  const user = open();
  expect(await screen.findByRole("heading", { name: "Earlier approvals" })).toBeTruthy();
  expect(screen.getByText("Reason: Withdrawn")).toBeTruthy();
  expect(screen.getAllByText("None yet")).toHaveLength(2);
  await user.selectOptions(screen.getByLabelText("Language"), "ta");
  expect(await screen.findByRole("heading", { name: "முந்தைய ஒப்புதல்கள்" })).toBeTruthy();
});
