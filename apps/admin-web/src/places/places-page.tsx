import { Button, Pill, Status } from "@marketplace/design-system";
import { Failure, Field, Waiting } from "@marketplace/web-core";
import { useState } from "react";
import { useTranslation } from "react-i18next";
import { EditButton, InUse, Panel, Table } from "../table";
import { type Place, type Places, type Route, usePlaces, useRoutes, useSaveRoute } from "./api";
import { kinds, placeErrors, toCheck } from "./names";
import { PlaceDialog } from "./place-dialog";

const SHOWN = 100;

export function PlacesPage() {
  const { t } = useTranslation();
  const places = usePlaces();
  const routes = useRoutes();
  const [editing, setEditing] = useState<{ place?: Place }>();
  const [saved, setSaved] = useState(false);
  if (!places.data || !routes.data) {
    return <Waiting error={places.error ?? routes.error} retry={() => Promise.all([places.refetch(), routes.refetch()])} />;
  }
  return (
    <div className="flex flex-col gap-5">
      <div className="flex flex-wrap items-center gap-x-6">
        <h1 className="text-2xl font-bold">{t("adminPlaces")}</h1>
        <div aria-live="polite">{saved && <Status tone="success">{t("savedMessage")}</Status>}</div>
      </div>
      <PlaceList
        places={places.data.places}
        edit={(place) => {
          setSaved(false);
          setEditing(place ? { place } : {});
        }}
      />
      <RouteList places={places.data.places} routes={routes.data} />
      {editing && (
        <PlaceDialog
          place={editing.place}
          areas={places.data.areas}
          onClose={() => setEditing(undefined)}
          onSaved={() => {
            setEditing(undefined);
            setSaved(true);
          }}
        />
      )}
    </div>
  );
}

function PlaceList({ places, edit }: { places: Places["places"]; edit: (place?: Place) => void }) {
  const { t } = useTranslation();
  const [words, setWords] = useState("");
  const [onlyToCheck, setOnlyToCheck] = useState(false);
  const asked = words.trim().toLowerCase();
  const found = places.filter(
    (place) =>
      (!onlyToCheck || toCheck(place)) &&
      [place.nameEn, place.nameTa, place.nameSi, place.aliases, place.parentName, place.companyName].some((name) => name?.toLowerCase().includes(asked)),
  );
  return (
    <Panel title={t("placeList")} note={t("placeCount", { shown: Math.min(found.length, SHOWN), all: places.length })} action={<Button onClick={() => edit()}>{t("placeAdd")}</Button>}>
      <div className="flex flex-wrap items-end gap-x-6 gap-y-3 border-b border-line p-4">
        <div className="flex-[1_1_15rem]">
          <Field label={t("placeSearch")} type="search" value={words} onChange={(e) => setWords(e.target.value)} />
        </div>
        <label className="flex min-h-11 items-center gap-3 font-medium">
          <input type="checkbox" className="size-5 accent-blue" checked={onlyToCheck} onChange={(e) => setOnlyToCheck(e.target.checked)} />
          {t("placeOnlyToCheck", { number: places.filter(toCheck).length })}
        </label>
      </div>
      {found.length === 0 ? (
        <p className="p-5 text-muted">{t("placeNone")}</p>
      ) : (
        <Table
          head={["fieldName", "placeKind", "placeArea", "placePosition", "fieldActive"]}
          rows={found.slice(0, SHOWN).map((place) => ({
            key: place.id,
            cells: [
              <span key="name">
                <span className="block font-semibold">{place.nameEn}</span>
                <span className="text-sm text-muted">{place.companyName ?? [place.nameTa, place.nameSi].filter(Boolean).join(" · ")}</span>
              </span>,
              t(kinds[place.type]),
              place.parentName,
              toCheck(place) ? (
                <Pill key="position" tone="wait">{t("placeToCheck")}</Pill>
              ) : (
                <span key="position" className="text-sm">{`${place.latitude.toFixed(4)}, ${place.longitude.toFixed(4)}`}</span>
              ),
              <InUse key="active" active={place.active} />,
            ],
            edit: <EditButton name={place.nameEn} onClick={() => edit(place)} />,
          }))}
        />
      )}
    </Panel>
  );
}

function RouteList({ places, routes }: { places: Place[]; routes: Route[] }) {
  const { t } = useTranslation();
  const save = useSaveRoute();
  const [from, setFrom] = useState("");
  const [to, setTo] = useState("");
  const [km, setKm] = useState("");
  const [hours, setHours] = useState("");
  const [minutes, setMinutes] = useState("");
  const usable = places.filter((place) => place.active && place.type !== "STOP").sort((a, b) => a.nameEn.localeCompare(b.nameEn));
  const duration = Number(hours) * 60 + Number(minutes);
  const complete = from && to && Number.isInteger(Number(km)) && Number(km) > 0 && Number.isInteger(duration) && duration >= 5;
  const time = (route: Route) => t("routeTime", { hours: Math.floor(route.minutes / 60), minutes: route.minutes % 60 });
  const select = (label: "routeFrom" | "routeTo", value: string, change: (value: string) => void) => (
    <Field label={t(label)}>
      {(props) => (
        <select {...props} value={value} onChange={(e) => change(e.target.value)}>
          <option value="">{t("notChosen")}</option>
          {usable.map((place) => (
            <option key={place.id} value={place.id}>
              {place.nameEn}
            </option>
          ))}
        </select>
      )}
    </Field>
  );
  return (
    <Panel title={t("routeList")} note={t("routeHelp")}>
      {routes.length === 0 ? (
        <p className="p-5 text-muted">{t("routeNone")}</p>
      ) : (
        <Table
          head={["routeFrom", "routeTo", "routeDistance", "routeDuration"]}
          rows={routes.map((route) => ({
            key: route.id,
            cells: [
              route.origin,
              route.destination,
              <span key="km">
                {route.distanceKm} km {route.estimated && <Pill tone="wait">{t("routeEstimate")}</Pill>}
              </span>,
              time(route),
            ],
            edit: (
              <EditButton
                name={`${route.origin} – ${route.destination}`}
                onClick={() => {
                  save.reset();
                  setFrom(route.originId);
                  setTo(route.destinationId);
                  setKm(String(route.distanceKm));
                  setHours(String(Math.floor(route.minutes / 60)));
                  setMinutes(String(route.minutes % 60));
                }}
              />
            ),
          }))}
        />
      )}
      <form
        noValidate
        aria-label={t("routeSet")}
        className="flex flex-col gap-4 p-5"
        onSubmit={(event) => {
          event.preventDefault();
          if (complete) save.mutate({ originId: from, destinationId: to, distanceKm: Number(km), minutes: duration });
        }}
      >
        <h3 className="font-bold">{t("routeSet")}</h3>
        <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-5">
          {select("routeFrom", from, setFrom)}
          {select("routeTo", to, setTo)}
          <Field label={t("routeKm")} inputMode="numeric" value={km} onChange={(e) => setKm(e.target.value)} />
          <Field label={t("routeHours")} inputMode="numeric" value={hours} onChange={(e) => setHours(e.target.value)} />
          <Field label={t("routeMinutes")} inputMode="numeric" value={minutes} onChange={(e) => setMinutes(e.target.value)} />
        </div>
        <Failure error={save.error} own={placeErrors} />
        <div className="flex flex-wrap items-center gap-4">
          <Button type="submit" disabled={!complete || save.isPending}>
            {t("actionSave")}
          </Button>
          <div aria-live="polite">{save.isSuccess && <Status tone="success">{t("savedMessage")}</Status>}</div>
        </div>
      </form>
    </Panel>
  );
}
