import { cn, Pill } from "@marketplace/design-system";
import { useDates, usePlaceName } from "@marketplace/web-core";
import { useTranslation } from "react-i18next";
import { Link } from "react-router";
import type { Trip } from "../api";
import { kindOf } from "./trips";

export function useRouteName() {
  const { name } = usePlaceName();
  return (trip: Trip) => `${name(trip.from)} → ${name(trip.to)}`;
}

export function TripTable({ trips }: { trips: Trip[] }) {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const route = useRouteName();
  const cell = "border-b border-line px-5 py-3 text-left align-middle";
  return (
    <div className="relative overflow-x-auto">
      <table className="w-full min-w-3xl border-collapse">
        <thead className="bg-canvas text-sm text-muted">
          <tr>
            {(["tripLeavesColumn", "tripRoute", "ownVan", "ownDriver", "tripSeatsSold", "tripType"] as const).map((column) => (
              <th key={column} scope="col" className={cn(cell, "font-semibold")}>
                {t(column)}
              </th>
            ))}
          </tr>
        </thead>
        <tbody>
          {trips.map((trip) => (
            <tr key={trip.id}>
              <td className={cell}>
                <Link to={`/trips/${trip.id}`} className="inline-flex min-h-11 items-center font-semibold text-blue-dark underline">
                  {dayTime(trip.departsAt)}
                </Link>
              </td>
              <td className={cell}>{route(trip)}</td>
              <td className={cell}>{trip.vehicle.registrationNumber}</td>
              <td className={cell}>{trip.driver?.fullName ?? t("ownNone")}</td>
              <td className={cell}>
                <SeatsSold trip={trip} />
              </td>
              <td className={cell}>
                <TripPill trip={trip} />
              </td>
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  );
}

export function SeatsSold({ trip }: { trip: Pick<Trip, "seats" | "seatsBooked"> }) {
  const { t } = useTranslation();
  return (
    <span className="flex max-w-28 flex-col gap-1">
      <span>{t("tripSold", { sold: trip.seatsBooked, count: trip.seats })}</span>
      <span aria-hidden className="h-1.5 rounded-full bg-line">
        <span className="block h-1.5 rounded-full bg-blue" style={{ width: `${(trip.seatsBooked / trip.seats) * 100}%` }} />
      </span>
    </span>
  );
}

export function TripPill({ trip }: { trip: Trip }) {
  const { t } = useTranslation();
  const { text, tone } = kindOf(trip);
  return <Pill tone={tone}>{t(text)}</Pill>;
}
