import { Button, Panel } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { HomePage, paperNames, useDates, useSessionStatus, Waiting } from "@marketplace/web-core";
import { useTranslation } from "react-i18next";
import { Link } from "react-router";
import { useCompany, useVehicles } from "./api";
import { type Todo, todos } from "./todo";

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
  if (company.data === undefined || (registered && !vehicles.data)) {
    return <Waiting error={company.error ?? vehicles.error} retry={() => Promise.all([company.refetch(), registered && vehicles.refetch()])} />;
  }
  const list = todos(company.data, vehicles.data ?? [], today);
  const text = (todo: Todo) =>
    t(texts[todo.kind], {
      vehicle: "vehicle" in todo ? `${todo.vehicle.title}, ${todo.vehicle.registrationNumber}` : "",
      paper: todo.kind === "paper" ? t(paperNames[todo.paper] ?? "docOther") : "",
      date: todo.kind === "paper" ? day(todo.date) : "",
    });
  return (
    <div className="flex max-w-4xl flex-col gap-5">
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
      <p className="text-muted">{t("ownTripsLater")}</p>
    </div>
  );
}
