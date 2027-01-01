import type { components } from "@marketplace/api-client";
import { Card, Pill, type PillTone } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { api, Field, useDates, usePlaceName, Waiting } from "@marketplace/web-core";
import { keepPreviousData, useQuery } from "@tanstack/react-query";
import { useState } from "react";
import { useTranslation } from "react-i18next";
import { Link } from "react-router";

type AdminTrip = components["schemas"]["AdminTrip"];

export const errors = { FORBIDDEN: "errorAdminOnly", TRIP_NOT_FOUND: "notFoundTitle" } as const;

const states = {
  DRAFT: ["tripDraft", "wait"],
  PUBLISHED: ["deskOnSale", "good"],
  PAUSED: ["tripPaused", "wait"],
  WITHDRAWN: ["tripNotOnSale", "plain"],
  IN_PROGRESS: ["tripOnRoad", "good"],
  COMPLETED: ["tripFinished", "plain"],
  CANCELLED: ["tripCancelled", "bad"],
} as const satisfies Record<AdminTrip["status"], readonly [MessageKey, PillTone]>;

export function TripState({ trip }: { trip: AdminTrip }) {
  const { t } = useTranslation();
  const [label, tone] = states[trip.status];
  return <Pill tone={tone}>{t(label)}</Pill>;
}

/** The van trips of all companies on one day, with their seats. */
export function VanTripsPage() {
  const { t } = useTranslation();
  const { today } = useDates();
  const [day, setDay] = useState(today);
  const [text, setText] = useState("");
  const { data, error, refetch } = useQuery({
    queryKey: ["van-trips", day],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/admin/trips", { params: { query: { day } }, signal })).data ?? [],
    placeholderData: keepPreviousData,
    retry: false,
    enabled: Boolean(day),
  });
  const wanted = text.trim().toLowerCase();
  const found = data?.filter((trip) => [trip.company, trip.vehicle.registrationNumber, trip.vehicle.title, trip.reference].some((one) => one.toLowerCase().includes(wanted)));
  return (
    <div className="flex max-w-5xl flex-col gap-5">
      <h1 className="text-2xl font-bold">{t("adminTrips")}</h1>
      <p className="text-muted">{t("adminTripsHelp")}</p>
      <search className="grid gap-3 sm:grid-cols-[2fr_1fr]">
        <Field type="search" label={t("adminTripsFind")} maxLength={100} value={text} onChange={(event) => setText(event.target.value)} />
        <Field type="date" label={t("tripDate")} value={day} onChange={(event) => setDay(event.target.value)} />
      </search>
      {!found ? (
        <Waiting part error={error} retry={refetch} own={errors} />
      ) : found.length === 0 ? (
        <p className="text-muted">{t("adminTripsNone")}</p>
      ) : (
        <ul className="flex flex-col gap-3">
          {found.map((trip) => (
            <li key={trip.id}>
              <TripCard trip={trip} />
            </li>
          ))}
        </ul>
      )}
    </div>
  );
}

function TripCard({ trip }: { trip: AdminTrip }) {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const { name } = usePlaceName();
  const numbers = [
    ["ownPassengerSeats", trip.totalSeats],
    ["seatsAvailable", trip.seats],
    ["seatsUnavailable", trip.notForSale],
    ["seatsBooked", trip.booked],
    ["seatsLeft", trip.free],
  ] as const;
  return (
    <Card className="flex flex-col gap-2 p-5">
      <div className="flex flex-wrap items-center justify-between gap-x-4 gap-y-2">
        <h2 className="text-lg font-bold">
          <Link to={`/trips/${trip.id}/seats`} className="inline-flex min-h-11 items-center text-blue-dark underline">
            {`${name(trip.from)} – ${name(trip.to)}, ${dayTime(trip.departsAt)}`}
          </Link>
        </h2>
        <TripState trip={trip} />
      </div>
      <p>{[trip.company, `${trip.vehicle.registrationNumber}, ${trip.vehicle.title}`, trip.reference].join(" · ")}</p>
      <dl className="flex flex-wrap gap-x-6 gap-y-1">
        {numbers.map(([label, value]) => (
          <div key={label} className="flex gap-2">
            <dt className="text-muted">{t(label)}</dt>
            <dd className="font-semibold">{value}</dd>
          </div>
        ))}
      </dl>
    </Card>
  );
}
