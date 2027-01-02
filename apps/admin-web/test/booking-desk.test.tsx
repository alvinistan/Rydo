import { appRoutes, changeLanguage, i18n, startI18n, startSession } from "@marketplace/web-core";
import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { I18nextProvider } from "react-i18next";
import { createMemoryRouter } from "react-router";
import { RouterProvider } from "react-router/dom";
import { beforeEach, expect, it, vi } from "vitest";
import { adminApp } from "../src/app";

const place = (en: string) => ({ en, ta: en, si: en });
const later = (hours: number) => new Date(Date.now() + hours * 3_600_000).toISOString();
const booking = {
  id: "b1",
  reference: "BK-AAAAA",
  status: "CONFIRMED",
  from: place("Colombo"),
  to: place("Jaffna"),
  departsAt: later(50),
  company: "Nila Travels",
  passengerCount: 2,
  passengers: [{ seatNo: "3" }, { seatNo: "4" }],
  fare: 9000,
  paymentMethod: "ONLINE",
  cancellation: { fee: 1800, percent: 80, refund: 7200, until: later(2) },
  options: { move: false, moveUntil: later(47), hold: true, holdUntil: later(47), tokenMonths: 6 },
};
const person = { id: "p1", fullName: "Priya Selvan", phone: "+94775550142", nicEnding: "000V", since: "2026-03-01T00:00:00Z" };

let sent: { path: string; body: unknown }[];
let refuse: string | undefined;

beforeEach(async () => {
  sent = [];
  refuse = undefined;
  vi.stubGlobal(
    "fetch",
    vi.fn(async (request: Request) => {
      const path = new URL(request.url).pathname.replace("/api/v1", "");
      if (path === "/config") return Response.json({ brandName: "Test Brand", timeZone: "Asia/Colombo", currency: "LKR" });
      if (path === "/auth/refresh") return Response.json({ next: "DONE", accessToken: "t" });
      if (request.method === "POST") {
        sent.push({ path, body: await request.clone().json() });
        if (path === "/admin/people/search") return Response.json([person]);
        return refuse ? Response.json({ code: refuse }, { status: 409 }) : new Response(null, { status: 204 });
      }
      if (path === "/admin/people/p1/bookings") {
        const line = { ...booking, service: "VAN", people: 2, wholeVan: false, cash: false, held: false, current: true };
        return Response.json({ person, bookings: [line, { ...line, reference: "BK-BBBBB", status: "CANCELLED", current: false, replacedBy: "BK-AAAAA" }] });
      }
      if (path === "/admin/bookings/BK-AAAAA") return Response.json({ booking, passenger: person });
      if (path === "/admin/audit-log") {
        const entry = { at: "2026-12-28T09:35:00Z", type: "BOOKING", actor: "Admin One", actorRole: "ADMIN" };
        return Response.json({ entries: [{ ...entry, id: "1", action: "BOOKING_OPENED" }, { ...entry, id: "2", action: "STATUS", actorRole: "CUSTOMER", actor: "Somebody" }] });
      }
      return Response.json([]);
    }),
  );
  await startI18n();
  await changeLanguage("en");
  await startSession("ADMIN_WEB");
});

function open(path: string) {
  const router = createMemoryRouter(appRoutes(adminApp), { initialEntries: [path] });
  render(
    <I18nextProvider i18n={i18n}>
      <QueryClientProvider client={new QueryClient()}>
        <RouterProvider router={router} />
      </QueryClientProvider>
    </I18nextProvider>,
  );
  return router;
}

it("finds a person by NIC, and never puts the number in the address", async () => {
  const router = open("/bookings");
  await userEvent.selectOptions(await screen.findByLabelText("Search with"), "NIC");
  await userEvent.type(screen.getByLabelText("Number"), "901234000V");
  await userEvent.click(screen.getByRole("button", { name: "Search" }));
  expect(await screen.findByRole("heading", { name: "Priya Selvan" })).toBeTruthy();
  expect(sent).toEqual([{ path: "/admin/people/search", body: { by: "NIC", number: "901234000V" } }]);
  expect(router.state.location.search).toBe("?person=p1");
  expect(screen.getByText("+94775550142, NIC ending 000V")).toBeTruthy();
  expect(screen.getByRole("link", { name: "BK-AAAAA" }).getAttribute("href")).toBe("/bookings/BK-AAAAA");
  expect(screen.getByText("Moved")).toBeTruthy();
});

it("cancels only with a reason and after a question, and sends the amount that was shown", async () => {
  open("/bookings/BK-AAAAA");
  await userEvent.click(await screen.findByRole("button", { name: "Cancel and refund" }));
  const start = screen.getAllByRole<HTMLButtonElement>("button", { name: "Cancel and refund" }).at(-1)!;
  expect(start.disabled).toBe(true);
  await userEvent.type(screen.getByLabelText("Reason"), "The passenger called");
  await userEvent.click(screen.getByRole("radio", { name: /Another amount/ }));
  await userEvent.type(screen.getByLabelText("Amount to send back"), "9001");
  expect(start.disabled).toBe(true);
  await userEvent.click(screen.getByRole("radio", { name: /By the refund policy/ }));
  await userEvent.click(start);
  expect(screen.getByText("Cancel this booking and send back LKR 7,200? This cannot be undone.")).toBeTruthy();
  await userEvent.click(screen.getByRole("button", { name: "No, go back" }));
  expect(sent).toEqual([]);

  refuse = "REFUND_CHANGED";
  await userEvent.click(screen.getAllByRole("button", { name: "Cancel and refund" }).at(-1)!);
  await userEvent.click(screen.getByRole("button", { name: "Yes, cancel and refund" }));
  expect((await screen.findByRole("alert")).textContent).toBe("The refund has changed. Check the new amount.");
  refuse = undefined;
  await userEvent.click(screen.getAllByRole("button", { name: "Cancel and refund" }).at(-1)!);
  await userEvent.click(screen.getByRole("button", { name: "Yes, cancel and refund" }));
  expect(await screen.findByText("The booking is cancelled.")).toBeTruthy();
  expect(sent.at(-1)).toEqual({ path: "/admin/bookings/BK-AAAAA/cancel", body: { byPolicy: true, refund: 7200, reason: "The passenger called" } });
});

it("shows what admins did, and lets them move a booking while that is off for passengers", async () => {
  open("/bookings/BK-AAAAA");
  expect(await screen.findByRole("button", { name: "Move to another van or date" })).toBeTruthy();
  expect(await screen.findByText("Admin One")).toBeTruthy();
  expect(screen.queryByText("Somebody")).toBeNull();
});
