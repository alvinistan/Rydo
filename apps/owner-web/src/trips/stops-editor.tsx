import { Button, Pill } from "@marketplace/design-system";
import { clockTime } from "@marketplace/shared-types";
import { api, Failure, Field, type Place, PlaceField, useDates, usePlaceName } from "@marketplace/web-core";
import { useState } from "react";
import { useTranslation } from "react-i18next";
import { useChange, useCompanyStops } from "../api";
import { type StopRow, tripErrors, type TripForm } from "./trips";

const nextKey = (rows: StopRow[]) => Math.max(0, ...rows.map((row) => row.key)) + 1;

interface StopsProps {
  form: Pick<TripForm, "from" | "to" | "leaves" | "stops">;
  arrives: Date | undefined;
  onChange: (stops: StopRow[]) => void;
  checked: boolean;
}

/** Where people get on and off. Without own stops that is the start and the end of the trip. */
export function StopsEditor({ form, arrives, onChange, checked }: StopsProps) {
  const { t } = useTranslation();
  const { timeZone } = useDates();
  const { name } = usePlaceName();
  const [open, setOpen] = useState(false);
  const end = arrives ? clockTime(arrives, timeZone) : "";
  const shown: StopRow[] =
    form.stops.length > 0
      ? form.stops
      : [
          { key: 1, kind: "PICKUP", place: form.from, time: form.leaves },
          { key: 2, kind: "DROPOFF", place: form.to, time: end },
        ];
  const own = useCompanyStops();
  const places: Place[] = (own.data ?? [])
    .filter((stop) => stop.active)
    .map((stop) => ({ id: stop.id, nameEn: stop.name, areaEn: stop.townEn, ...(stop.townTa && { areaTa: stop.townTa }), ...(stop.townSi && { areaSi: stop.townSi }) }));
  const change = (key: number, part: Partial<StopRow>) => onChange(shown.map((row) => (row.key === key ? { ...row, ...part } : row)));

  return (
    <div className="flex flex-col gap-3">
      <div className="flex flex-wrap items-center gap-2">
        {shown.map(
          (row) =>
            row.place && (
              <Pill key={row.key} tone="plain">
                {t(row.kind === "PICKUP" ? "tripPickupAt" : "tripDropoffAt", { place: name(row.place), time: row.time || "--:--" })}
              </Pill>
            ),
        )}
        <Button variant="outline" aria-expanded={open} disabled={!form.from || !form.to || !form.leaves} onClick={() => setOpen(!open)}>
          {t("tripEditStops")}
        </Button>
      </div>
      {open && (
        <div className="flex flex-col gap-4 rounded-xl bg-canvas p-4">
          {shown.map((row, index) => {
            const label = `${t(row.kind === "PICKUP" ? "tripPickup" : "tripDropoff")} ${index + 1}`;
            return (
              <div key={row.key} role="group" aria-label={label} className="flex flex-wrap items-end gap-3">
                <div className="flex-[1_1_9rem]">
                  <Field label={t("tripStopKind")}>
                    {(props) => (
                      <select {...props} value={row.kind} onChange={(e) => change(row.key, { kind: e.target.value === "PICKUP" ? "PICKUP" : "DROPOFF" })}>
                        <option value="PICKUP">{t("tripPickup")}</option>
                        <option value="DROPOFF">{t("tripDropoff")}</option>
                      </select>
                    )}
                  </Field>
                </div>
                <div className="flex-[2_1_12rem]">
                  <PlaceField label={t("tripPlace")} own={places} value={row.place} onChange={(place) => change(row.key, { place })} error={checked && !row.place ? t("errorNeeded") : undefined} />
                </div>
                <div className="flex-[1_1_8rem]">
                  <Field label={t("tripTime")} type="time" value={row.time} onChange={(e) => change(row.key, { time: e.target.value })} error={checked && !row.time ? t("errorNeeded") : undefined} />
                </div>
                <Button variant="outline" disabled={shown.length <= 2} aria-label={`${t("ownRemove")}: ${label}`} onClick={() => onChange(shown.filter((other) => other.key !== row.key))}>
                  {t("ownRemove")}
                </Button>
              </div>
            );
          })}
          <div className="flex flex-wrap gap-3">
            <Button variant="outline" disabled={shown.length >= 20} onClick={() => onChange([...shown, { key: nextKey(shown), kind: "PICKUP", place: undefined, time: "" }])}>
              {t("tripAddPickup")}
            </Button>
            <Button variant="outline" disabled={shown.length >= 20} onClick={() => onChange([...shown, { key: nextKey(shown), kind: "DROPOFF", place: undefined, time: "" }])}>
              {t("tripAddDropoff")}
            </Button>
            {form.stops.length > 0 && (
              <Button variant="outline" onClick={() => onChange([])}>
                {t("tripPlainStops")}
              </Button>
            )}
          </div>
          <NewStop />
        </div>
      )}
    </div>
  );
}

/** A place that only this company uses, such as its office. */
function NewStop() {
  const { t } = useTranslation();
  const [name, setName] = useState("");
  const [town, setTown] = useState<Place>();
  const add = useChange(async (body: { name: string; townId: string }) => {
    await api.POST("/api/v1/owner/stops", { body: { ...body, active: true } });
    setName("");
    setTown(undefined);
  });
  return (
    <div role="group" aria-label={t("tripOwnStop")} className="flex flex-col gap-3 border-t border-line pt-4">
      <p className="font-semibold">{t("tripOwnStop")}</p>
      <div className="flex flex-wrap items-end gap-3">
        <div className="flex-[2_1_12rem]">
          <Field label={t("tripOwnStopName")} maxLength={100} value={name} onChange={(e) => setName(e.target.value)} />
        </div>
        <div className="flex-[1_1_12rem]">
          <PlaceField label={t("ownTown")} value={town} onChange={setTown} />
        </div>
        <Button variant="outline" disabled={!name.trim() || !town || add.isPending} onClick={() => town && add.mutate({ name: name.trim(), townId: town.id })}>
          {t("tripOwnStopSave")}
        </Button>
      </div>
      <Failure error={add.error} own={{ ...tripErrors, PLACE_AREA_WRONG: "errorTripStopTown" }} />
      {add.isSuccess && <p role="status">{t("tripOwnStopSaved")}</p>}
    </div>
  );
}
