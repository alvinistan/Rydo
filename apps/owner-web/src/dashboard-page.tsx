import { Button, Panel } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { HomePage, paperNames, useDates, useSessionStatus, Waiting } from "@marketplace/web-core";
import { useTranslation } from "react-i18next";
import { Link } from "react-router";
import { useCompany, useTrips, useVehicles } from "./api";
import { type Todo, todos } from "./todo";
import { TripTable } from "./trips/trip-table";
import { groupOf } from "./trips/trips";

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
  const { day, today } = useDates();
  const company = useCompany();
  const registered = Boolean(company.data);
  const vehicles = useVehicles(registered);
  const trips = useTrips(registered);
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
  return (
    <div className="flex max-w-6xl flex-col gap-5">
      <h1 className="text-2xl font-bold">{company.data ? t("ownHello", { name: company.data.displayName }) : t("ownerWelcome")}</h1>
      <Panel title={t("ownTodo")}>
        {list.length === 0 && <p className="text-muted">{t("ownTodoNone")}</p>}
        {list.map((todo) => (
          <div key={text(todo)} className="flex flex-wrap items-center justify-between gap-3 border-b border-line pb-4 last:border-0 last:pb-0">
            <span className="min-w-0 flex-1 basis-60 font-semibold">{text(todo)}</span>
            <Button asChild variant="outline">
              <Link to={todo.to} aria-label={`${t("ownOpen")}: ${text(todo)}`}>
                {t("ownOpen")}
              </Link>
            </Button>
          </div>
        ))}
      </Panel>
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
