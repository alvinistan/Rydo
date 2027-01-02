import { Button, Panel } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { api, HomePage, paperNames, useCompany, useDates, useMoney, useSessionStatus, useTrips, useVehicles, Waiting } from "@marketplace/web-core";
import { useQuery } from "@tanstack/react-query";
import { useTranslation } from "react-i18next";
import { Link } from "react-router";
import { type Todo, todos } from "./todo";
import { TripTable, useRouteName } from "./trips/trip-table";
import { groupOf, sellsFew } from "./trips/trips";

const texts = {
  register: "ownTodoStart",
  company: "ownTodoCompany",
  bank: "ownTodoBank",
  firstVehicle: "ownTodoFirstVehicle",
  vehicle: "ownTodoVehicle",
  driver: "ownTodoDriver",
  paper: "ownTodoPaper",
} as const satisfies Record<Todo["kind"], MessageKey>;

export function DashboardPage() {
  return useSessionStatus() === "in" ? <Dashboard /> : <HomePage welcome="ownerWelcome" />;
}

function Dashboard() {
  const { t } = useTranslation();
  const { day, dayTime, dayOfWeek, today } = useDates();
  const money = useMoney();
  const route = useRouteName();
  const company = useCompany();
  const registered = Boolean(company.data);
  const vehicles = useVehicles(registered);
  const trips = useTrips(registered);
  const sells = registered && company.data?.carSharingOnly === false;
  const leads = useQuery({ queryKey: ["hire-leads"], queryFn: async ({ signal }) => (await api.GET("/api/v1/private-hires/leads", { signal })).data ?? [], enabled: sells, retry: false });
  const earnings = useQuery({ queryKey: ["earnings"], queryFn: async ({ signal }) => (await api.GET("/api/v1/owner/earnings", { signal })).data, enabled: sells, retry: false });
  if (company.data === undefined || (registered && (!vehicles.data || !trips.data))) {
    return (
      <Waiting
        error={company.error ?? vehicles.error ?? trips.error}
        retry={() => Promise.all([company.refetch(), registered && vehicles.refetch(), registered && trips.refetch()])}
      />
    );
  }
  const now = new Date();
  const coming = (trips.data ?? []).filter((trip) => groupOf(trip, now) === "coming");
  const list = todos(company.data, vehicles.data ?? [], today);
  const text = (todo: Todo) =>
    t(texts[todo.kind], {
      vehicle: "vehicle" in todo ? `${todo.vehicle.title}, ${todo.vehicle.registrationNumber}` : "",
      paper: todo.kind === "paper" ? t(paperNames[todo.paper] ?? "docOther") : "",
      date: todo.kind === "paper" ? day(todo.date) : "",
    });
  const unanswered = (leads.data ?? []).filter((lead) => lead.status === "OPEN" && lead.quotes.length === 0).length;
  const rows = [
    ...(unanswered > 0 ? [{ to: "/full-van-hire", text: t("ownTodoHire", { count: unanswered }) }] : []),
    ...coming
      .filter((trip) => sellsFew(trip, now))
      .map((trip) => ({ to: `/trips/${trip.id}`, text: t("ownTodoFew", { trip: `${route(trip)}, ${dayTime(trip.departsAt)}`, sold: trip.seatsBooked, count: trip.seats }) })),
    ...list.map((todo) => ({ to: todo.to, text: text(todo) })),
  ];
  return (
    <div className="flex max-w-6xl flex-col gap-5">
      <h1 className="text-2xl font-bold">{company.data ? t("ownHello", { name: company.data.displayName }) : t("ownerWelcome")}</h1>
      <Panel title={t("ownTodo")}>
        {rows.length === 0 && <p className="text-muted">{t("ownTodoNone")}</p>}
        {rows.map((todo) => (
          <div key={todo.text} className="flex flex-wrap items-center justify-between gap-3 border-b border-line pb-4 last:border-0 last:pb-0">
            <span className="min-w-0 flex-1 basis-60 font-semibold">{todo.text}</span>
            <Button asChild variant="outline">
              <Link to={todo.to} aria-label={`${t("ownOpen")}: ${todo.text}`}>
                {t("ownOpen")}
              </Link>
            </Button>
          </div>
        ))}
      </Panel>
      {earnings.data && (
        <Panel title={t("earnNext", { day: dayOfWeek(earnings.data.nextPayoutOn) })}>
          <div className="flex flex-wrap items-center justify-between gap-3">
            <p className="text-3xl font-bold">{money(earnings.data.nextAmount)}</p>
            <Link to="/earnings" className="inline-flex min-h-11 items-center font-semibold text-blue-dark underline">
              {t("earnTitle")}
            </Link>
          </div>
        </Panel>
      )}
      {coming.length > 0 && (
        <Panel
          title={t("tripNext")}
          className="p-0"
          action={
            <Link to="/trips" className="inline-flex min-h-11 items-center font-semibold text-blue-dark underline">
              {t("tripAll")}
            </Link>
          }
        >
          <TripTable trips={coming.slice(0, 6)} />
        </Panel>
      )}
      {vehicles.data?.some((vehicle) => vehicle.canTravel) && (
        <Link to="/new-return-trip" className="flex flex-col gap-2 rounded-2xl bg-navy p-5 text-white">
          <span className="text-xl font-bold">{t("tripEmpty")}</span>
          <span className="text-canvas">{t("tripEmptyHelp")}</span>
          <span className="font-semibold">{t("tripNew")}</span>
        </Link>
      )}
    </div>
  );
}
