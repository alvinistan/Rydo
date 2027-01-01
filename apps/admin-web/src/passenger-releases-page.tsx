import type { components } from "@marketplace/api-client";
import { Button, Card, cn, Panel, Pill, type PillTone } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { api, Failure, Field, useDates, usePlaceName, Waiting } from "@marketplace/web-core";
import { keepPreviousData, useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { type SyntheticEvent, useDeferredValue, useState } from "react";
import { useTranslation } from "react-i18next";
import { Rows } from "./car-sharing/desk";

type Trip = components["schemas"]["PassengerReleaseTrip"];
type Service = components["schemas"]["TravelService"];
type Settings = components["schemas"]["PassengerReleaseSettings"];

const ROOT = "/api/v1/admin/passenger-releases";
const KEY = "passenger-releases";
const errors = { FORBIDDEN: "errorAdminOnly", ALREADY_RELEASED: "errorReleased", NO_PASSENGERS: "errorNoPassengers", TRIP_NOT_POSSIBLE: "errorTripOver" } as const;
const services = { VAN: "relVans", CAR_SHARING: "relCars" } as const satisfies Record<Service, MessageKey>;
const states = {
  NOT_RELEASED: { text: "relNot", tone: "plain" },
  SCHEDULED: { text: "relScheduled", tone: "wait" },
  MANUALLY_RELEASED: { text: "relManually", tone: "good" },
  AUTOMATICALLY_RELEASED: { text: "relAutomatically", tone: "good" },
} as const satisfies Record<Trip["status"], { text: MessageKey; tone: PillTone }>;

/** Owners and drivers see who travels only after somebody here, or the clock, has released it. */
export function PassengerReleasesPage() {
  const { t } = useTranslation();
  const [service, setService] = useState<Service>("VAN");
  const [text, setText] = useState("");
  const [empty, setEmpty] = useState(false);
  const query = { booked: !empty, text: useDeferredValue(text.trim()) };
  const settings = useQuery({ queryKey: [KEY, "settings"], queryFn: async ({ signal }) => (await api.GET(`${ROOT}/settings`, { signal })).data, retry: false });
  const trips = useQuery({
    queryKey: [KEY, "trips", service, query],
    queryFn: async ({ signal }) => (await api.GET(`${ROOT}/{service}/trips`, { params: { path: { service }, query }, signal })).data ?? [],
    placeholderData: keepPreviousData,
    refetchInterval: 60_000,
    retry: false,
  });
  return (
    <div className="flex max-w-5xl flex-col gap-5">
      <h1 className="text-2xl font-bold">{t("relPage")}</h1>
      <p className="text-muted">{t("relHelp")}</p>
      <Panel title={t("relAutomatic")}>
        {settings.data ? <SettingsForm key={JSON.stringify(settings.data)} now={settings.data} /> : <Waiting part error={settings.error} retry={settings.refetch} own={errors} />}
      </Panel>
      <h2 className="text-xl font-bold">{t("relTrips")}</h2>
      <fieldset className="flex flex-wrap gap-2">
        <legend className="sr-only">{t("relService")}</legend>
        {(Object.keys(services) as Service[]).map((one) => (
          <label key={one} className={cn("flex min-h-11 cursor-pointer items-center gap-2 rounded-xl border-2 bg-surface px-4 font-semibold", one === service ? "border-blue" : "border-line")}>
            <input type="radio" name="service" checked={one === service} onChange={() => setService(one)} className="size-5 accent-blue" />
            {t(services[one])}
          </label>
        ))}
      </fieldset>
      <Field type="search" label={t("relFind")} maxLength={100} value={text} onChange={(event) => setText(event.target.value)} />
      <label className="flex min-h-11 items-center gap-3 self-start font-semibold">
        <input type="checkbox" className="size-5 accent-blue" checked={empty} onChange={(event) => setEmpty(event.target.checked)} />
        {t("relEmptyToo")}
      </label>
      {trips.data ? (
        <Rows rows={trips.data.map((trip) => ({ id: trip.tripId, trip }))}>{({ trip }) => <TripCard trip={trip} />}</Rows>
      ) : (
        <Waiting part error={trips.error} retry={trips.refetch} own={errors} />
      )}
      <History />
    </div>
  );
}

function SettingsForm({ now }: { now: Settings }) {
  const { t } = useTranslation();
  const queries = useQueryClient();
  const [automatic, setAutomatic] = useState(now.automatic);
  const [hours, setHours] = useState(String(now.hoursBefore));
  const [checked, setChecked] = useState(false);
  const save = useMutation({
    mutationFn: async () => (await api.PUT(`${ROOT}/settings`, { body: { automatic, hoursBefore: Number(hours) } })).data,
    onSuccess: () => queries.invalidateQueries({ queryKey: [KEY] }),
  });
  const wrong = !/^\d{1,3}$/.test(hours.trim()) || Number(hours) < 1 || Number(hours) > 168;
  const submit = (event: SyntheticEvent) => {
    event.preventDefault();
    setChecked(true);
    if (!wrong) save.mutate();
  };
  return (
    <form noValidate onSubmit={submit} className="flex flex-col gap-4">
      <label className="flex min-h-11 items-center gap-3 self-start font-semibold">
        <input type="checkbox" className="size-5 accent-blue" checked={automatic} onChange={(event) => setAutomatic(event.target.checked)} />
        {t("relOn")}
      </label>
      <Field
        label={t("relHours")}
        type="number"
        inputMode="numeric"
        min={1}
        max={168}
        className="max-w-32"
        value={hours}
        onChange={(event) => setHours(event.target.value)}
        error={checked && wrong ? t("relHoursWrong") : undefined}
      />
      <div className="flex flex-wrap gap-2">
        {[2, 4, 6, 12, 24].map((one) => (
          <Button key={one} variant="outline" aria-label={`${t("relHours")}: ${one}`} aria-pressed={hours === String(one)} onClick={() => setHours(String(one))}>
            {one}
          </Button>
        ))}
      </div>
      <p className="text-sm text-muted">{t("relCounts")}</p>
      <Failure error={save.error} own={errors} />
      <Button type="submit" className="self-start" disabled={save.isPending || (automatic === now.automatic && hours === String(now.hoursBefore))}>
        {t("actionSave")}
      </Button>
    </form>
  );
}

/** When it was or will be released, and by whom. */
function useWhen() {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  return ({ releasedAt, releasedBy, releasesAt }: { releasedAt?: string; releasedBy?: string; releasesAt?: string }) => {
    if (releasedAt) return releasedBy ? t("relDoneBy", { time: dayTime(releasedAt), name: releasedBy }) : t("relDone", { time: dayTime(releasedAt) });
    return releasesAt && t("relAt", { time: dayTime(releasesAt) });
  };
}

function TripCard({ trip }: { trip: Trip }) {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const { name } = usePlaceName();
  const when = useWhen();
  const queries = useQueryClient();
  const [asks, setAsks] = useState(false);
  const release = useMutation({
    mutationFn: () => api.POST(`${ROOT}/{service}/trips/{id}`, { params: { path: { service: trip.service, id: trip.tripId } } }),
    onSuccess: () => setAsks(false),
    onSettled: () => queries.invalidateQueries({ queryKey: [KEY] }),
  });
  const state = states[trip.status];
  const numbers: [MessageKey, number][] = [
    ["goPassengers", trip.passengers],
    ["privWomen", trip.women],
    ["privMen", trip.men],
    ...(trip.notStated > 0 ? [["privNotStated", trip.notStated] as [MessageKey, number]] : []),
    ["privSeats", trip.seats],
    ["privBookings", trip.bookings],
  ];
  return (
    <Card className="flex flex-col gap-2 p-5">
      <div className="flex flex-wrap items-center justify-between gap-x-4 gap-y-2">
        <h3 className="text-lg font-bold">{t("findTitle", { from: name(trip.from), to: name(trip.to) })}</h3>
        <Pill tone={state.tone}>{t(state.text)}</Pill>
      </div>
      <p>{[dayTime(trip.departsAt), trip.reference, trip.owner].join(" · ")}</p>
      <p className="font-semibold">{numbers.map(([label, number]) => `${t(label)}: ${number}`).join(" · ")}</p>
      <p className="text-muted">{when(trip)}</p>
      <Failure error={release.error} own={errors} />
      {!trip.releasedAt && trip.bookings > 0 && !asks && (
        <Button variant="outline" className="self-start" aria-label={`${t("relButton")}: ${trip.reference}`} onClick={() => setAsks(true)}>
          {t("relButton")}
        </Button>
      )}
      {asks && !trip.releasedAt && (
        <>
          <p className="font-semibold">{t("relSure")}</p>
          <div className="flex flex-wrap gap-3">
            <Button disabled={release.isPending} onClick={() => release.mutate()}>
              {t("relButton")}
            </Button>
            <Button variant="outline" onClick={() => setAsks(false)}>
              {t("ownBack")}
            </Button>
          </div>
        </>
      )}
    </Card>
  );
}

function History() {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const { name } = usePlaceName();
  const when = useWhen();
  const { data, error, refetch } = useQuery({ queryKey: [KEY, "history"], queryFn: async ({ signal }) => (await api.GET(`${ROOT}/history`, { signal })).data, retry: false });
  if (!data) return <Waiting part error={error} retry={refetch} own={errors} />;
  const line = "flex flex-col border-b border-line py-2 last:border-0";
  return (
    <>
      <Panel title={t("relHistory")}>
        <ul className="flex flex-col">
          {data.releases.map((one) => (
            <li key={one.tripId} className={line}>
              <span className="font-semibold">{`${t("findTitle", { from: name(one.from), to: name(one.to) })}, ${dayTime(one.departsAt)}`}</span>
              <span className="text-muted">{[t(services[one.service]), one.reference, t(states[one.status].text), when(one)].join(" · ")}</span>
            </li>
          ))}
          {data.releases.length === 0 && <li className="text-muted">{t("relNone")}</li>}
        </ul>
      </Panel>
      <Panel title={t("relChanges")}>
        <ul className="flex flex-col">
          {data.changes.map((one) => (
            <li key={one.at} className={line}>
              <span className="font-semibold">{one.automatic ? t("relSetOn", { hours: one.hoursBefore }) : t("relSetOff")}</span>
              <span className="text-muted">{[one.by, dayTime(one.at)].filter(Boolean).join(", ")}</span>
            </li>
          ))}
          {data.changes.length === 0 && <li className="text-muted">{t("relNone")}</li>}
        </ul>
      </Panel>
    </>
  );
}
