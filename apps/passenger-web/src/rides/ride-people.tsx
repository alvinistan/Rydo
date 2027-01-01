import type { components } from "@marketplace/api-client";
import { Button, Panel, Pill } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { api, Failure, PassengerNumbers, useChange, useDates, usePlaceName, Waiting } from "@marketplace/web-core";
import { useState } from "react";
import { useTranslation } from "react-i18next";
import { Link } from "react-router";
import { Tick } from "./ride-form";
import { isRunning, type Ride, rideErrors } from "./rides";
import { Sure } from "./sure";
import { useRideNumbers, useRidePeople } from "./use-rides";

type Person = components["schemas"]["CarTripPassenger"];

const presence = {
  ON_BOARD: { text: "boardAboard", tone: "good" },
  TRAVELLED: { text: "rideTravelled", tone: "plain" },
  ABSENT: { text: "boardMissed", tone: "bad" },
} as const satisfies Partial<Record<Person["presence"], { text: MessageKey; tone: string }>>;

/** Before the release there is only how many women and men travel, and from the boarding on the booking numbers. */
const called = (person: Person) => person.fullName ?? person.booking;

/** Who has paid for a seat. On the day of the trip the owner marks who gets on, starts and finishes. */
export function People({ ride }: { ride: Ride }) {
  const { t } = useTranslation();
  const { data, error, refetch } = useRidePeople(ride.id);
  const numbers = useRideNumbers(ride.id).data;
  const running = isRunning(ride, new Date());
  const board = useChange((booking: string) => api.POST("/api/v1/car-sharing/owner/trips/{id}/bookings/{booking}/board", { params: { path: { id: ride.id, booking } } }));
  const undo = useChange((booking: string) => api.DELETE("/api/v1/car-sharing/owner/trips/{id}/bookings/{booking}/board", { params: { path: { id: ride.id, booking } } }));
  const busy = board.isPending || undo.isPending;
  return (
    <>
      <Panel title={t("ridePeople")}>
        <p className="font-semibold">{t("rideSold", { booked: ride.bookedSeats, count: ride.seats })}</p>
        {ride.heldSeats > 0 && <p className="text-muted">{t("ridePaying", { count: ride.heldSeats })}</p>}
        {numbers && numbers.bookings > 0 && <PassengerNumbers numbers={numbers} />}
        <Failure error={board.error ?? undo.error} own={rideErrors} />
        {data ? (
          <ul className="flex flex-col">
            {data.map((person) => (
              <PersonRow key={person.seat} person={person}>
                {running && person.presence === "EXPECTED" && (
                  <Button
                    variant="outline"
                    className="self-start"
                    aria-label={t("rideBoardWho", { name: called(person) })}
                    disabled={busy}
                    onClick={() => board.mutate(person.bookingId)}
                  >
                    {t("rideBoard")}
                  </Button>
                )}
                {running && person.presence === "ON_BOARD" && (
                  <button type="button" className="min-h-11 self-start font-semibold text-blue-dark underline" disabled={busy} onClick={() => undo.mutate(person.bookingId)}>
                    {t("rideUndo")}
                  </button>
                )}
                {(ride.status === "PUBLISHED" || ride.status === "IN_PROGRESS") && (
                  <Link
                    to={`/share-your-car/messages/${person.bookingId}`}
                    aria-label={`${t("msgPassenger")}, ${called(person)}`}
                    className="inline-flex min-h-11 items-center self-start font-semibold text-blue-dark underline"
                  >
                    {t("msgPassenger")}
                  </Link>
                )}
                <Link
                  to={`/share-your-car/trips/${ride.id}/report/${person.bookingId}`}
                  aria-label={`${t("safeReport")}, ${called(person)}`}
                  className="inline-flex min-h-11 items-center self-start font-semibold text-blue-dark underline"
                >
                  {t("safeReport")}
                </Link>
              </PersonRow>
            ))}
            {data.length === 0 && numbers?.bookings === 0 && <li className="text-muted">{t("ridePeopleNone")}</li>}
          </ul>
        ) : (
          <Waiting part error={error} retry={refetch} />
        )}
      </Panel>
      {data && (running || (ride.status === "PUBLISHED" && ride.bookedSeats > 0)) && <Run ride={ride} people={data} />}
    </>
  );
}

function PersonRow({ person, children }: { person: Person; children: React.ReactNode }) {
  const { t } = useTranslation();
  const { time } = useDates();
  const { name } = usePlaceName();
  const state = person.presence === "EXPECTED" ? undefined : presence[person.presence];
  return (
    <li className="flex flex-col gap-1 border-b border-line py-2 last:border-0">
      <span className="flex flex-wrap items-center justify-between gap-x-4">
        <span className="font-semibold">{called(person)}</span>
        {state && <Pill tone={state.tone}>{t(state.text)}</Pill>}
        {person.phone && (
          <a href={`tel:${person.phone}`} className="inline-flex min-h-11 items-center font-semibold text-blue-dark underline">
            {person.phone}
          </a>
        )}
      </span>
      <span className="text-muted">
        {[t("seatOne", { label: person.seat }), person.fullName && person.booking].filter(Boolean).join(", ")}
      </span>
      {person.pickup && person.dropoff && (
        <span className="text-muted">
          {name(person.pickup.place)}, {time(person.pickup.at)} → {name(person.dropoff.place)}, {time(person.dropoff.at)}
        </span>
      )}
      {children}
    </li>
  );
}

function Run({ ride, people }: { ride: Ride; people: Person[] }) {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const path = { params: { path: { id: ride.id } } };
  const [absent, setAbsent] = useState<string[]>([]);
  const start = useChange(() => api.POST("/api/v1/car-sharing/owner/trips/{id}/start", path));
  // One ticket is for all seats of a booking, so they come or stay away together.
  const missing = [...new Set(people.filter((person) => person.presence === "EXPECTED").map((person) => person.bookingId))];
  const complete = useChange(() => api.POST("/api/v1/car-sharing/owner/trips/{id}/complete", { ...path, body: { absent: absent.filter((id) => missing.includes(id)) } }));
  const names = (booking: string) =>
    people
      .filter((person) => person.bookingId === booking)
      .map((person) => person.fullName ?? `${person.booking} (${person.seat})`)
      .join(", ");
  const now = new Date();
  if (ride.status !== "IN_PROGRESS") {
    const early = new Date(ride.startsFrom) > now;
    return (
      <Panel title={t("rideRun")}>
        <p className="text-muted">{t("rideRunHelp")}</p>
        {early && <p>{t("goStartFrom", { time: dayTime(ride.startsFrom) })}</p>}
        <Failure error={start.error} own={rideErrors} />
        {!early && <Sure action={t("goStart")} question={t("rideStartSure")} disabled={start.isPending} onSure={() => start.mutate()} />}
      </Panel>
    );
  }
  return (
    <Panel title={t("rideRun")}>
      {missing.length > 0 && (
        <fieldset className="flex flex-col gap-2">
          <legend className="font-semibold">{t("boardWho")}</legend>
          <p className="text-muted">{t("rideAbsentHelp")}</p>
          {missing.map((booking) => (
            <Tick
              key={booking}
              label={names(booking)}
              on={absent.includes(booking)}
              onChange={(on) => setAbsent((before) => (on ? [...before, booking] : before.filter((id) => id !== booking)))}
            />
          ))}
        </fieldset>
      )}
      <Failure error={complete.error} own={rideErrors} />
      <Sure action={t("goFinish")} question={t("goFinishSure")} disabled={complete.isPending || new Date(ride.departsAt) > now} onSure={() => complete.mutate()} />
    </Panel>
  );
}
