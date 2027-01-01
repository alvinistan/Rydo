import { Button, Facts, Panel } from "@marketplace/design-system";
import { api, Failure, Field, type Trip, useChange, useDates, useMoney, usePlaceName, useTrip, useVansForTrip, Waiting } from "@marketplace/web-core";
import { type ReactNode, useState } from "react";
import { useTranslation } from "react-i18next";
import { Link, useParams } from "react-router";
import { TripCash } from "./trip-cash";
import { TripExtras } from "./trip-extras";
import { TripEditor } from "./trip-form";
import { TripSeatsPanel } from "./trip-seats";
import { TripPassengers } from "./trip-passengers";
import { TripPill, useRouteName } from "./trip-table";
import { driverProblems, isHired, tripErrors } from "./trips";

export function TripPage() {
  const { id } = useParams();
  const trip = useTrip(id);
  if (!trip.data) return <Waiting error={trip.error} retry={trip.refetch} own={tripErrors} />;
  return <Details key={trip.data.id} trip={trip.data} />;
}

function Details({ trip }: { trip: Trip }) {
  const { t } = useTranslation();
  const { dayTime, time } = useDates();
  const { name } = usePlaceName();
  const route = useRouteName();
  const money = useMoney();
  const [editing, setEditing] = useState(false);
  const path = { params: { path: { id: trip.id } } };
  const unpublish = useChange(() => api.POST("/api/v1/trips/{id}/unpublish", path));
  const cancel = useChange((reason: string) => api.POST("/api/v1/trips/{id}/cancel", { ...path, body: { reason, refundPassengers: trip.seatsBooked > 0 } }));
  const untouched = trip.seatsBooked === 0 && trip.seatsHeld === 0;
  const draft = trip.status === "DRAFT";
  if (editing && draft) {
    return (
      <div className="flex max-w-6xl flex-col gap-5">
        <h1 className="text-2xl font-bold">{route(trip)}</h1>
        <TripEditor trip={trip} onDone={() => setEditing(false)} />
      </div>
    );
  }
  return (
    <div className="flex max-w-6xl flex-col gap-5">
      <div className="flex flex-wrap items-center gap-3">
        <h1 className="text-2xl font-bold">{route(trip)}</h1>
        <TripPill trip={trip} />
      </div>
      {draft && <p className="text-muted">{t("tripDraftHelp")}</p>}
      <div className="grid items-start gap-5 lg:grid-cols-2">
        <Panel title={t("tripDetails")}>
          <Facts
            rows={[
              [t("tripReference"), trip.reference],
              [t("tripLeaves"), dayTime(trip.departsAt)],
              [t("tripArrives"), dayTime(trip.arrivesAt)],
              [t("tripStarted"), trip.startedAt && dayTime(trip.startedAt)],
              [t("tripEnded"), trip.completedAt && dayTime(trip.completedAt)],
              [t("ownVan"), `${trip.vehicle.registrationNumber}, ${trip.vehicle.title}`],
              [t("tripSeatsSold"), t("tripSold", { sold: trip.seatsBooked, count: trip.seats })],
              [t("tripSeat"), trip.seatPrice === undefined ? undefined : money(trip.seatPrice)],
              [t("tripFullVan"), trip.wholeVehiclePrice === undefined ? undefined : money(trip.wholeVehiclePrice)],
              [t("tripNote"), trip.description],
            ]}
          />
        </Panel>
        <Panel title={t("tripStops")}>
          <ol className="flex flex-col gap-2">
            {trip.stops.map((stop) => (
              <li key={stop.id}>{t(stop.kind === "PICKUP" ? "tripPickupAt" : "tripDropoffAt", { place: name(stop.place), time: time(stop.at) })}</li>
            ))}
          </ol>
        </Panel>
      </div>
      <TripSeatsPanel trip={trip} />
      {!draft && trip.driver && <Driver trip={trip} />}
      {(trip.status === "IN_PROGRESS" || (trip.status === "PUBLISHED" && trip.seatsBooked > 0)) && <Run trip={trip} />}
      {trip.seatsBooked > 0 && <TripPassengers trip={trip.id} />}
      {trip.seatsBooked > 0 && <TripCash trip={trip.id} />}
      {isHired(trip) && <TripExtras trip={trip.id} />}
      {(draft || trip.status === "PUBLISHED") && (
        <Panel title={t("tripChange")}>
          {!untouched && <p className="text-muted">{t("errorTripPassengers")}</p>}
          <Failure error={unpublish.error ?? cancel.error} own={tripErrors} />
          <div className="flex flex-wrap items-start gap-3">
            {trip.seatsBooked > 0 && !isHired(trip) && (
              <Button asChild>
                <Link to={`/trips/${trip.id}/move`}>{t("moveTitle")}</Link>
              </Button>
            )}
            {draft ? (
              <Button onClick={() => setEditing(true)}>{t("tripContinue")}</Button>
            ) : (
              <Button variant="outline" disabled={!untouched || unpublish.isPending} onClick={() => unpublish.mutate()}>
                {t("tripUnpublish")}
              </Button>
            )}
            <WithReason
              action={t("tripCancel")}
              title={trip.seatsBooked > 0 ? t("tripCancelRefund", { count: trip.seatsBooked }) : t("tripCancelSure")}
              disabled={(trip.seatsBooked === 0 && !untouched) || cancel.isPending || new Date(trip.departsAt) <= new Date()}
              onSure={(reason) => cancel.mutate(reason)}
            />
          </div>
        </Panel>
      )}
    </div>
  );
}

/** For a driver whose phone does not work, or a trip that the driver forgot to finish. */
function Run({ trip }: { trip: Trip }) {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const path = { params: { path: { id: trip.id } } };
  const start = useChange(() => api.POST("/api/v1/trips/{id}/start", path));
  const complete = useChange(() => api.POST("/api/v1/trips/{id}/complete", path));
  const running = trip.status === "IN_PROGRESS";
  const from = running ? trip.departsAt : trip.startsFrom;
  const early = new Date(from) > new Date();
  const step = running ? complete : start;
  return (
    <Panel title={t("tripRun")}>
      <p className="text-muted">{t("tripRunHelp")}</p>
      {early && !running && <p>{t("goStartFrom", { time: dayTime(from) })}</p>}
      <Failure error={step.error} own={tripErrors} />
      <Button className="self-start" disabled={early || step.isPending} onClick={() => step.mutate()}>
        {t(running ? "goFinish" : "goStart")}
      </Button>
    </Panel>
  );
}

function Driver({ trip }: { trip: Trip }) {
  const { t } = useTranslation();
  const [next, setNext] = useState("");
  const vans = useVansForTrip(trip.status === "PUBLISHED" ? { departsAt: trip.departsAt, arrivesAt: trip.arrivesAt } : undefined);
  const others = vans.data?.find((van) => van.id === trip.vehicle.id)?.drivers.filter((d) => d.id !== trip.driver?.id) ?? [];
  const replace = useChange((reason: string) =>
    api.POST("/api/v1/trips/{id}/assignments/replace-driver", { params: { path: { id: trip.id } }, body: { driverId: next, reason } }),
  );
  return (
    <Panel title={t("ownDriver")}>
      <Facts
        rows={[
          [t("ownDriver"), trip.driver?.fullName],
          [t("ownPhone"), trip.driver?.phone],
        ]}
      />
      {others.length > 0 && (
        <div className="flex flex-wrap items-end gap-3">
          <Field label={t("tripOtherDriver")}>
            {(props) => (
              <select {...props} value={next} onChange={(e) => setNext(e.target.value)}>
                <option value="">{t("ownChoose")}</option>
                {others.map((d) => (
                  <option key={d.id} value={d.id} disabled={Boolean(d.problem)}>
                    {d.problem ? `${d.fullName}: ${t(driverProblems[d.problem])}` : d.fullName}
                  </option>
                ))}
              </select>
            )}
          </Field>
          <WithReason action={t("tripReplace")} title={t("tripReplaceHelp")} disabled={!next || replace.isPending} onSure={(reason) => replace.mutate(reason, { onSuccess: () => setNext("") })} />
        </div>
      )}
      <Failure error={replace.error} own={tripErrors} />
    </Panel>
  );
}

/** A step that is written down with a reason. */
function WithReason({ action, title, disabled, onSure }: { action: ReactNode; title: string; disabled: boolean; onSure: (reason: string) => void }) {
  const { t } = useTranslation();
  const [open, setOpen] = useState(false);
  const [reason, setReason] = useState("");
  if (!open) {
    return (
      <Button variant="outline" disabled={disabled} onClick={() => setOpen(true)}>
        {action}
      </Button>
    );
  }
  return (
    <form
      role="alertdialog"
      aria-label={title}
      className="flex w-full flex-col gap-3 rounded-xl bg-canvas p-4"
      onSubmit={(event) => {
        event.preventDefault();
        onSure(reason.trim());
        setOpen(false);
        setReason("");
      }}
    >
      <p className="font-semibold">{title}</p>
      <Field label={t("tripReason")} maxLength={300} value={reason} onChange={(e) => setReason(e.target.value)} />
      <div className="flex flex-wrap gap-3">
        <Button type="submit" disabled={disabled || !reason.trim()}>
          {action}
        </Button>
        <Button variant="outline" onClick={() => setOpen(false)}>
          {t("ownBack")}
        </Button>
      </div>
    </form>
  );
}
