import { Card, cn, Panel } from "@marketplace/design-system";
import { useDates, Waiting } from "@marketplace/web-core";
import { useTranslation } from "react-i18next";
import { Link } from "react-router";
import { type Driver, type Trip, useCompany, useDrivers, useTrips, useVehicles, type Vehicle } from "../api";
import { NoCompany } from "../no-company";
import { useRouteName } from "./trip-table";
import { NewTripButton } from "./trips-page";
import { kindOf } from "./trips";

const DAYS = 8;

/** The next days of every van. A trip is on the day on which it leaves. */
export function SchedulePage() {
  const { t } = useTranslation();
  const { today, day } = useDates();
  const company = useCompany();
  const registered = Boolean(company.data);
  const vehicles = useVehicles(registered);
  const drivers = useDrivers(registered);
  const trips = useTrips(registered);
  if (company.data === null) return <NoCompany />;
  if (!vehicles.data || !drivers.data || !trips.data) {
    return (
      <Waiting
        error={company.error ?? vehicles.error ?? drivers.error ?? trips.error}
        retry={() => (company.data ? Promise.all([vehicles.refetch(), drivers.refetch(), trips.refetch()]) : company.refetch())}
      />
    );
  }
  const start = Date.parse(`${today}T00:00:00Z`);
  const days = Array.from({ length: DAYS }, (_, i) => new Date(start + i * 86_400_000).toISOString().slice(0, 10));
  return (
    <div className="flex max-w-7xl flex-col gap-5">
      <h1 className="text-2xl font-bold">{t("tripSchedulesFrom", { from: day(days[0] ?? today), until: day(days[DAYS - 1] ?? today) })}</h1>
      <Panel title={t("tripScheduleTitle")} action={<NewTripButton />} className="p-0">
        {vehicles.data.length === 0 ? (
          <p className="p-5 text-muted">{t("ownVehicleNone")}</p>
        ) : (
          <Week days={days} vehicles={vehicles.data} drivers={drivers.data} trips={trips.data.filter((trip) => trip.status !== "CANCELLED" && trip.status !== "WITHDRAWN")} />
        )}
      </Panel>
      <Card className="flex flex-col gap-1.5 p-5">
        <h2 className="text-lg font-bold">{t("tripScheduleRules")}</h2>
        <p className="text-muted">{t("tripScheduleRulesHelp")}</p>
      </Card>
    </div>
  );
}

function Week({ days, vehicles, drivers, trips }: { days: string[]; vehicles: Vehicle[]; drivers: Driver[]; trips: Trip[] }) {
  const { t } = useTranslation();
  const { shortDay, calendarDay } = useDates();
  const cell = "border-b border-line px-4 py-3 text-left align-top";
  return (
    <div className="relative overflow-x-auto">
      <table className="w-full min-w-5xl table-fixed border-collapse">
        <thead className="bg-canvas text-sm text-muted">
          <tr>
            <th scope="col" className={cn(cell, "w-40 font-semibold")}>
              {t("tripVanAndDriver")}
            </th>
            {days.map((date) => (
              <th key={date} scope="col" className={cn(cell, "font-semibold")}>
                {shortDay(date)}
              </th>
            ))}
          </tr>
        </thead>
        <tbody>
          {vehicles.map((vehicle) => {
            const usual = vehicle.drivers.find((d) => d.role === "PRIMARY" && d.current);
            const driver = drivers.find((d) => d.id === usual?.driverId);
            const own = trips.filter((trip) => trip.vehicle.id === vehicle.id);
            return (
              <tr key={vehicle.id}>
                <th scope="row" className={cell}>
                  <span className="block font-semibold">{vehicle.registrationNumber}</span>
                  <span className="text-sm font-normal text-muted">{usual?.name ?? t("ownNoDriver")}</span>
                </th>
                {days.map((date) => {
                  const list = own.filter((trip) => calendarDay(trip.departsAt) === date);
                  const away = driver?.leave.some((leave) => leave.from <= date && date <= leave.to);
                  return (
                    <td key={date} className={cell}>
                      {list.map((trip) => (
                        <Entry key={trip.id} trip={trip} />
                      ))}
                      {list.length === 0 && <span className="text-sm text-muted">{t(!vehicle.canTravel ? "tripNotOnSale" : away ? "tripDayOff" : "tripFree")}</span>}
                    </td>
                  );
                })}
              </tr>
            );
          })}
        </tbody>
      </table>
    </div>
  );
}

function Entry({ trip }: { trip: Trip }) {
  const { t } = useTranslation();
  const { time } = useDates();
  const route = useRouteName();
  return (
    <Link to={`/trips/${trip.id}`} className="flex min-h-11 flex-col py-0.5">
      <span className="text-sm font-semibold text-blue-dark underline">{time(trip.departsAt)}</span>
      <span className="text-sm text-muted">{route(trip)}</span>
      {trip.status === "DRAFT" && <span className="text-sm font-medium text-orange-text">{t(kindOf(trip).text)}</span>}
    </Link>
  );
}
