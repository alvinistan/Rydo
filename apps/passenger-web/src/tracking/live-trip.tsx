import { Card, Pill, RouteMap } from "@marketplace/design-system";
import { useDates, usePlaceName } from "@marketplace/web-core";
import { useEffect, useState } from "react";
import { useTranslation } from "react-i18next";
import type { Tracking } from "./use-live-trip";

/** The map with the van, and when it arrives. */
export function LiveTrip({ trip }: { trip: Tracking }) {
  const { t } = useTranslation();
  const { name } = usePlaceName();
  const { time, dayTime } = useDates();
  const { now } = trip;
  if (now.state === "ENDED") return <p className="text-lg">{t("trackEnded")}</p>;
  const stops = trip.stops.map((stop) => ({ name: name(stop.place), latitude: stop.latitude, longitude: stop.longitude }));
  return (
    <div className="flex flex-col gap-5">
      <div className="flex flex-col items-start gap-2">
        <RouteMap stops={stops} at={now.position} label={t("trackMap", { from: name(trip.from), to: name(trip.to) })} />
        {now.position && <Age at={now.position.at} />}
      </div>
      {now.state === "WAITING" && (
        <p>
          {dayTime(trip.departsAt)}. {t("trackWaiting")}
        </p>
      )}
      {now.state === "ON_THE_ROAD" && !now.position && <p>{t("trackNoPlace")}</p>}
      {now.arrivesAt && (
        <div className="flex flex-wrap items-center justify-between gap-3">
          <p className="flex flex-col">
            <span className="text-sm text-muted">{t("trackArrives", { place: name(trip.dropoff) })}</span>
            <span className="text-3xl font-bold">{time(now.arrivesAt)}</span>
          </p>
          <Pill tone={now.lateMinutes ? "wait" : "good"}>{now.lateMinutes ? t("trackLate", { minutes: now.lateMinutes }) : t("trackOnTime")}</Pill>
        </div>
      )}
      <Card className="flex flex-col gap-1">
        <span className="font-semibold">{trip.driver}</span>
        <span className="text-muted">
          {trip.vehicle}, {trip.registrationNumber}
        </span>
        <span className="text-muted">{trip.company}</span>
      </Card>
      <p className="text-sm text-muted">{t("trackEstimate")}</p>
    </div>
  );
}

/** How old the last known place is. */
export function Age({ at }: { at: string }) {
  const { t } = useTranslation();
  const [now, setNow] = useState(Date.now);
  useEffect(() => {
    const timer = setInterval(() => setNow(Date.now()), 1_000);
    return () => clearInterval(timer);
  }, []);
  const seconds = Math.max(0, Math.round((now - Date.parse(at)) / 1000));
  const fresh = seconds < 60;
  return (
    <span className="inline-flex items-center gap-2 text-sm font-semibold">
      <span aria-hidden className={`size-2 rounded-full ${fresh ? "bg-green" : "bg-orange"}`} />
      {fresh ? t("trackSeconds", { seconds }) : t("trackMinutes", { minutes: Math.floor(seconds / 60) })}
    </span>
  );
}
