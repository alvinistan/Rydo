import { Button, Facts, Panel } from "@marketplace/design-system";
import { amount } from "@marketplace/shared-types";
import { api, Failure, Field, useChange, useDates, useMoney, usePlaceName, Waiting } from "@marketplace/web-core";
import { useState } from "react";
import { useTranslation } from "react-i18next";
import { Link, useParams } from "react-router";
import { RidePill } from "./my-rides-page";
import { RideEditor, Tick } from "./ride-form";
import { problems, type Ride, rideErrors, whole, wishes } from "./rides";
import { Sure } from "./sure";
import { useRide, useRidePeople } from "./use-rides";

export function RidePage() {
  const { id = "" } = useParams();
  const { data, error, refetch } = useRide(id);
  return data ? <Details key={data.id} ride={data} /> : <Waiting error={error} retry={refetch} own={rideErrors} />;
}

function Details({ ride }: { ride: Ride }) {
  const { t } = useTranslation();
  const { dayTime, time } = useDates();
  const { name } = usePlaceName();
  const luggage = useLuggage();
  const [editing, setEditing] = useState(false);
  const path = { params: { path: { id: ride.id } } };
  const publish = useChange(() => api.POST("/api/v1/car-sharing/owner/trips/{id}/publish", path));
  const unpublish = useChange(() => api.POST("/api/v1/car-sharing/owner/trips/{id}/unpublish", path));
  const cancel = useChange(() => api.POST("/api/v1/car-sharing/owner/trips/{id}/cancel", { ...path, body: { refundPassengers: ride.bookedSeats > 0 } }));
  const busy = publish.isPending || unpublish.isPending || cancel.isPending;
  const draft = ride.status === "DRAFT";
  const onSale = ride.status === "PUBLISHED" && new Date(ride.departsAt) > new Date();
  const title = t("findTitle", { from: name(ride.from), to: name(ride.to) });
  if (editing) {
    return (
      <div className="flex max-w-3xl flex-col gap-5">
        <h1 className="text-2xl font-bold">{t("rideEdit")}</h1>
        <RideEditor ride={ride} onDone={() => setEditing(false)} />
      </div>
    );
  }
  return (
    <div className="flex max-w-3xl flex-col gap-5">
      <Link to="/share-your-car/trips" className="inline-flex min-h-11 items-center self-start font-semibold text-blue-dark underline">
        {t("rideMine")}
      </Link>
      <div className="flex flex-wrap items-center justify-between gap-3">
        <h1 className="text-2xl font-bold">
          {title}
          <span className="block text-base font-normal text-muted">{dayTime(ride.departsAt)}</span>
        </h1>
        <RidePill ride={ride} />
      </div>
      {draft && (
        <Panel title={t("tripDraft")}>
          <p>{t("rideDraftHelp")}</p>
          {ride.problem && <p className="font-medium text-orange-text">{t(problems[ride.problem])}</p>}
          <Failure error={publish.error} own={rideErrors} />
          <Button className="self-start" disabled={busy} onClick={() => publish.mutate()}>
            {t("tripPublish")}
          </Button>
        </Panel>
      )}
      <Panel title={t("tripDetailsTitle")}>
        <ol className="flex flex-col gap-1.5">
          {ride.stops.map((stop) => (
            <li key={stop.id} className="flex flex-wrap justify-between gap-x-4">
              <span className="font-semibold">{name(stop.place)}</span>
              <span className="text-muted">{time(stop.at)}</span>
            </li>
          ))}
        </ol>
        <Facts
          rows={[
            [t("rideCar"), `${ride.vehicle}, ${ride.registrationNumber}`],
            [t("rideLuggage"), luggage(ride)],
            [t("rideDetour"), String(ride.detourKm)],
            [t("rideWishes"), ride.wishes.map((wish) => t(wishes[wish])).join(", ") || t("ownNone")],
            [t("tripReference"), ride.reference],
          ]}
        />
        {ride.planId && (
          <Link to={`/share-your-car/weekly/${ride.planId}`} className="inline-flex min-h-11 items-center self-start font-semibold text-blue-dark underline">
            {t("rideWeeklyOne")}
          </Link>
        )}
      </Panel>
      {!draft && ride.status !== "CANCELLED" && <People ride={ride} />}
      {(draft || onSale) && (
        <>
          <Seats ride={ride} />
          <Price ride={ride} />
          <Panel title={t("rideEdit")}>
            <Failure error={unpublish.error ?? cancel.error} own={rideErrors} />
            <div className="flex flex-wrap items-start gap-3">
              {!ride.planId && (
                <Button variant="outline" disabled={busy} onClick={() => (draft ? setEditing(true) : unpublish.mutate(undefined, { onSuccess: () => setEditing(true) }))}>
                  {t(draft ? "rideEdit" : "tripUnpublish")}
                </Button>
              )}
              <Sure
                action={t(ride.planId ? "rideSkip" : "tripCancel")}
                question={ride.bookedSeats > 0 ? t("tripCancelRefund", { count: ride.bookedSeats }) : t(ride.planId ? "rideSkipSure" : "tripCancelSure")}
                disabled={busy}
                onSure={() => cancel.mutate()}
              />
            </div>
          </Panel>
        </>
      )}
    </div>
  );
}

function People({ ride }: { ride: Ride }) {
  const { t } = useTranslation();
  const { time } = useDates();
  const { name } = usePlaceName();
  const { data, error, refetch } = useRidePeople(ride.id);
  return (
    <Panel title={t("ridePeople")}>
      <p className="font-semibold">{t("rideSold", { booked: ride.bookedSeats, count: ride.seats })}</p>
      {ride.heldSeats > 0 && <p className="text-muted">{t("ridePaying", { count: ride.heldSeats })}</p>}
      {data ? (
        <ul className="flex flex-col">
          {data.map((person) => (
            <li key={person.seat} className="flex flex-col border-b border-line py-2 last:border-0">
              <span className="flex flex-wrap justify-between gap-x-4">
                <span className="font-semibold">{person.fullName}</span>
                {person.phone && (
                  <a href={`tel:${person.phone}`} className="inline-flex min-h-11 items-center font-semibold text-blue-dark underline">
                    {person.phone}
                  </a>
                )}
              </span>
              <span className="text-muted">
                {t("seatOne", { label: person.seat })}, {person.booking}
              </span>
              <span className="text-muted">
                {name(person.pickup.place)}, {time(person.pickup.at)} → {name(person.dropoff.place)}, {time(person.dropoff.at)}
              </span>
            </li>
          ))}
          {data.length === 0 && <li className="text-muted">{t("ridePeopleNone")}</li>}
        </ul>
      ) : (
        <Waiting part error={error} retry={refetch} />
      )}
    </Panel>
  );
}

function Seats({ ride }: { ride: Ride }) {
  const { t } = useTranslation();
  const [text, setText] = useState(String(ride.seats));
  const least = Math.max(1, ride.bookedSeats + ride.heldSeats);
  const seats = whole(text, least, ride.mostSeats);
  const save = useChange((count: number) => api.PUT("/api/v1/car-sharing/owner/trips/{id}/seats", { params: { path: { id: ride.id } }, body: { seats: count } }));
  return (
    <Panel title={t("rideSeats")}>
      <div className="flex flex-wrap items-end gap-3">
        <div className="flex-[1_1_10rem]">
          <Field
            label={t("rideUpTo", { count: ride.mostSeats })}
            type="number"
            inputMode="numeric"
            min={least}
            max={ride.mostSeats}
            value={text}
            onChange={(e) => setText(e.target.value)}
            error={seats === undefined ? t("errorRideNumber", { from: least, to: ride.mostSeats }) : undefined}
          />
        </div>
        <Button variant="outline" disabled={!seats || seats === ride.seats || save.isPending} onClick={() => seats && save.mutate(seats)}>
          {t("rideSeatsSave")}
        </Button>
      </div>
      <Failure error={save.error} own={rideErrors} />
    </Panel>
  );
}

function Price({ ride }: { ride: Ride }) {
  const { t } = useTranslation();
  const money = useMoney();
  const [text, setText] = useState(String(ride.seatPrice));
  const [negotiable, setNegotiable] = useState(ride.negotiable);
  const price = amount(text);
  const save = useChange((body: { seatPrice: number; negotiable: boolean }) => api.PUT("/api/v1/car-sharing/owner/trips/{id}/price", { params: { path: { id: ride.id } }, body }));
  return (
    <Panel title={`${t("ridePrice")}: ${money(ride.seatPrice)}`}>
      <Field label={t("tripSeatPrice")} inputMode="decimal" value={text} onChange={(e) => setText(e.target.value)} error={price ? undefined : t("errorAmount")} />
      <Tick label={t("rideNegotiable")} on={negotiable} onChange={setNegotiable} />
      <p className="text-sm text-muted">{t("ridePriceHelp")}</p>
      <Failure error={save.error} own={rideErrors} />
      <Button
        variant="outline"
        className="self-start"
        disabled={!price || (price === ride.seatPrice && negotiable === ride.negotiable) || save.isPending}
        onClick={() => price && save.mutate({ seatPrice: price, negotiable })}
      >
        {t("ridePriceSave")}
      </Button>
    </Panel>
  );
}

/** "1 for each person, 20 kg each" */
export function useLuggage() {
  const { t } = useTranslation();
  return ({ bags, bagKg }: { bags?: number; bagKg?: number }) =>
    bags ? (bagKg ? t("rideBagsKg", { count: bags, kg: bagKg }) : t("rideBagsEach", { count: bags })) : t("ownNone");
}
