import type { components } from "@marketplace/api-client";
import { Button, Card, Panel, Pill } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { api, Failure, Field, MoveTable, useDates, useMoney, usePlaceName, Waiting } from "@marketplace/web-core";
import { useMutation } from "@tanstack/react-query";
import { type FormEvent, useState } from "react";
import { useTranslation } from "react-i18next";
import { Link, useSearchParams } from "react-router";
import { bookingStates, errors, type PersonBooking, usePersonBookings } from "./api";

type Search = components["schemas"]["PersonSearch"];

/** Finds a passenger by the whole number. Only the id of the person is in the address, never a number. */
export function FindPage() {
  const { t } = useTranslation();
  const [params, setParams] = useSearchParams();
  const person = params.get("person");
  const [by, setBy] = useState<Search["by"]>("PHONE");
  const [number, setNumber] = useState("");
  const search = useMutation({
    mutationFn: async () => (await api.POST("/api/v1/admin/people/search", { body: { by, number: number.trim() } })).data ?? [],
    onSuccess: (found) => setParams(found[0] && found.length === 1 ? { person: found[0].id } : {}),
  });
  const find = (event: FormEvent) => {
    event.preventDefault();
    if (number.trim()) search.mutate();
  };
  const found = search.data;
  return (
    <div className="flex max-w-6xl flex-col gap-5">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <h1 className="text-2xl font-bold">{t("manageTitle")}</h1>
        <Button asChild variant="outline">
          <Link to="/ticket-holds">{t("manageHolds")}</Link>
        </Button>
      </div>
      <Panel title={t("manageFind")}>
        <form className="flex flex-wrap items-end gap-3" onSubmit={find}>
          <Field label={t("manageWith")}>
            {(props) => (
              <select {...props} value={by} onChange={(event) => setBy(event.target.value as Search["by"])}>
                <option value="PHONE">{t("phoneNumber")}</option>
                <option value="NIC">{t("nicNumber")}</option>
              </select>
            )}
          </Field>
          <Field
            label={t("valueNumber")}
            type={by === "PHONE" ? "tel" : "text"}
            autoComplete="off"
            maxLength={30}
            value={number}
            onChange={(event) => setNumber(event.target.value)}
          />
          <Button type="submit" disabled={search.isPending || !number.trim()}>
            {t("manageSearch")}
          </Button>
        </form>
        <Failure error={search.error} own={errors} />
        <div aria-live="polite">{found?.length === 0 && <p className="font-medium">{t("manageNobody")}</p>}</div>
        {found && found.length > 1 && (
          <ul className="flex flex-col gap-2">
            {found.map((one) => (
              <li key={one.id}>
                <Button variant="outline" onClick={() => setParams({ person: one.id })}>
                  {[one.fullName ?? t("manageNoName"), one.phone].filter(Boolean).join(", ")}
                </Button>
              </li>
            ))}
          </ul>
        )}
        <p className="text-sm text-muted">{t("manageSearchNote")}</p>
      </Panel>
      {person && !search.isPending && found?.length !== 0 && <Person key={person} id={person} />}
    </div>
  );
}

function Person({ id }: { id: string }) {
  const { t } = useTranslation();
  const { dayOf } = useDates();
  const { data, error, refetch } = usePersonBookings(id);
  if (!data) return <Waiting part error={error} retry={refetch} own={errors} />;
  const { person, bookings } = data;
  const current = bookings.filter((one) => one.current);
  const earlier = bookings.filter((one) => !one.current);
  return (
    <>
      <Card className="flex flex-wrap items-center justify-between gap-4 p-5">
        <div>
          <h2 className="text-xl font-bold">{person.fullName ?? t("manageNoName")}</h2>
          <p className="text-muted">{[person.phone, person.nicEnding && t("manageNicEnding", { ending: person.nicEnding })].filter(Boolean).join(", ")}</p>
        </div>
        <div className="flex flex-wrap gap-2">
          <Pill tone="plain">{t("manageSince", { day: dayOf(person.since) })}</Pill>
          <Pill tone="plain">{t("manageCount", { count: bookings.length })}</Pill>
        </div>
      </Card>
      <Bookings title="manageCurrent" none="manageCurrentNone" bookings={current} />
      {earlier.length > 0 && <Bookings title="manageEarlier" bookings={earlier} />}
    </>
  );
}

function Bookings({ title, none, bookings }: { title: MessageKey; none?: MessageKey; bookings: PersonBooking[] }) {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const money = useMoney();
  const { name } = usePlaceName();
  return (
    <Panel title={t(title)}>
      {bookings.length === 0 && none ? (
        <p className="text-muted">{t(none)}</p>
      ) : (
        <MoveTable
          head={["moveBooking", "relService", "caseTrip", "holdSeats", "manageFare", "holdStatus"]}
          rows={bookings.map((one) => ({
            key: one.reference,
            cells: [
              <Link
                key="link"
                to={one.service === "VAN" ? `/bookings/${one.reference}` : `/car-sharing/bookings/${one.reference}`}
                className="inline-flex min-h-11 items-center font-semibold whitespace-nowrap text-blue-dark underline"
              >
                {one.reference}
              </Link>,
              t(one.service === "CAR_SHARING" ? "scopeCarSharing" : one.wholeVan ? "scopeVan" : "scopeSeats"),
              <span key="trip">
                <span className="block">{dayTime(one.departsAt)}</span>
                <span className="block text-muted">{`${name(one.from)} → ${name(one.to)}`}</span>
              </span>,
              one.wholeVan ? t("hireVan") : String(one.people),
              <span key="fare">
                <span className="block whitespace-nowrap">{money(one.fare)}</span>
                {one.cash && <span className="block text-sm text-muted">{t("bookingsCash")}</span>}
              </span>,
              <State key="state" booking={one} />,
            ],
          }))}
        />
      )}
    </Panel>
  );
}

function State({ booking }: { booking: PersonBooking }) {
  const { t } = useTranslation();
  if (booking.held) return <Pill tone="wait">{t("holdHeld")}</Pill>;
  if (booking.replacedBy) return <Pill tone="plain">{t("mineMoved")}</Pill>;
  const [text, tone] = bookingStates[booking.status as keyof typeof bookingStates];
  return <Pill tone={tone}>{t(text)}</Pill>;
}
