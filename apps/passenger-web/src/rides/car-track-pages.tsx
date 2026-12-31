import { Button, Card, Facts, MessagePage, Panel, Pill, RouteMap } from "@marketplace/design-system";
import { api, hasCode, useDates, usePlaceName, Waiting } from "@marketplace/web-core";
import { useTranslation } from "react-i18next";
import { Link, useLocation, useParams } from "react-router";
import { Age } from "../tracking/live-trip";
import { Share, type ShareCalls } from "../tracking/pages";
import { type CarTracking, useLiveTrip } from "../tracking/use-live-trip";

/** Where the car of an own booking is. */
export function TrackCarPage() {
  const { t } = useTranslation();
  const { id = "" } = useParams();
  const { data, error, isFetching, refetch } = useLiveTrip(
    `car ${id}`,
    async (signal) => (await api.GET("/api/v1/car-sharing/bookings/{id}/tracking", { params: { path: { id } }, signal })).data,
  );
  if (!data) return <Waiting error={isFetching ? undefined : error} retry={refetch} />;
  return (
    <div className="mx-auto flex w-full max-w-2xl flex-col gap-5">
      <h1 className="text-3xl font-bold">{t(data.now.state === "ON_THE_ROAD" ? "rideTrackTitle" : "rideTrackShow")}</h1>
      <LiveCar trip={data} note={t("rideTrackOnly")} />
      {data.now.state !== "ENDED" && <Share booking={`car ${id}`} help={t("rideShareHelp")} calls={carShare(id)} />}
      {data.now.state !== "ENDED" && (
        <Button variant="outline" asChild>
          <Link to={`/car-bookings/${id}/messages`}>{t("msgOwner")}</Link>
        </Button>
      )}
      <Button variant="outline" asChild>
        <Link to={`/car-bookings/${id}/safety`}>{t("safeTitle")}</Link>
      </Button>
      <Button variant="outline" asChild>
        <Link to={`/car-bookings/${id}`}>{t("mineDetails")}</Link>
      </Button>
    </div>
  );
}

function carShare(booking: string): ShareCalls {
  const path = { params: { path: { id: booking } } };
  return {
    read: async (signal) => (await api.GET("/api/v1/car-sharing/bookings/{id}/share", { ...path, signal })).data,
    start: async () => (await api.POST("/api/v1/car-sharing/bookings/{id}/share", path)).data,
    stop: () => api.DELETE("/api/v1/car-sharing/bookings/{id}/share", path),
  };
}

/** For family and friends with a link, without a login. The secret stands behind the #, which browsers do not send to servers. */
export function FollowCarPage() {
  const { t } = useTranslation();
  const { name } = usePlaceName();
  const token = useLocation().hash.slice(1);
  const { data, error, isFetching, refetch } = useLiveTrip(
    `shared car ${token}`,
    async (signal) => (await api.POST("/api/v1/car-sharing/shared-trip", { body: { token }, signal })).data,
  );
  if (!token || hasCode(error, "SHARE_NOT_FOUND")) return <MessagePage title={t("followGone")} />;
  if (!data) return <Waiting error={isFetching ? undefined : error} retry={refetch} />;
  const { traveller, dropoff, now } = data;
  return (
    <div className="mx-auto flex w-full max-w-2xl flex-col gap-5">
      <h1 className="text-3xl font-bold">
        {traveller && now.state === "ON_THE_ROAD" ? t("rideFollowTitle", { name: traveller, place: name(dropoff) }) : t("followTitle")}
      </h1>
      <LiveCar trip={data} note={t("rideFollowOnly")} />
    </div>
  );
}

function CarMap({ trip }: { trip: CarTracking }) {
  const { t } = useTranslation();
  const { name } = usePlaceName();
  const { position } = trip.now;
  const stops = trip.stops.map((stop) => ({ name: name(stop.place), latitude: stop.latitude, longitude: stop.longitude }));
  return (
    <div className="flex flex-col items-start gap-2">
      <RouteMap stops={stops} at={position} label={t("trackMap", { from: name(trip.from), to: name(trip.to) })} />
      {position && <Age at={position.at} />}
    </div>
  );
}

function LiveCar({ trip, note }: { trip: CarTracking; note: string }) {
  const { t } = useTranslation();
  const { name } = usePlaceName();
  const { time, dayTime } = useDates();
  const { now } = trip;
  if (now.state === "ENDED") return <p className="text-lg">{t("trackEnded")}</p>;
  return (
    <div className="flex flex-col gap-5">
      <CarMap trip={trip} />
      {now.state === "WAITING" && (
        <p>
          {dayTime(trip.departsAt)}. {t("rideTrackWaiting")}
        </p>
      )}
      {now.state === "ON_THE_ROAD" && !now.position && <p>{t("rideTrackNoPlace")}</p>}
      {now.arrivesAt && (
        <div className="flex flex-wrap items-center justify-between gap-3">
          <p className="flex flex-col">
            <span className="text-sm text-muted">{t("trackArrives", { place: name(trip.dropoff) })}</span>
            <span className="text-3xl font-bold">{time(now.arrivesAt)}</span>
          </p>
          <span className="flex flex-wrap gap-2">
            {now.kmLeft !== undefined && <Pill tone="plain">{t("rideTrackLeft", { km: now.kmLeft })}</Pill>}
            <Pill tone={now.lateMinutes ? "wait" : "good"}>{now.lateMinutes ? t("trackLate", { minutes: now.lateMinutes }) : t("trackOnTime")}</Pill>
          </span>
        </div>
      )}
      <Card className="flex flex-col gap-1">
        <span className="font-semibold">{trip.driver}</span>
        <span className="text-muted">
          {trip.car}, {trip.registrationNumber}
        </span>
      </Card>
      <p className="text-sm text-muted">{note}</p>
    </div>
  );
}

/** For the owner: what the passengers see. The phone with the Android app sends the place. */
export function OnTheWay({ ride }: { ride: string }) {
  const { t } = useTranslation();
  const { name } = usePlaceName();
  const { time } = useDates();
  const { data, error, isFetching, refetch } = useLiveTrip(
    `ride ${ride}`,
    async (signal) => (await api.GET("/api/v1/car-sharing/owner/trips/{id}/tracking", { params: { path: { id: ride } }, signal })).data,
  );
  if (data?.now.state === "ENDED") return null;
  return (
    <Panel title={t("rideTrackShow")}>
      {data ? (
        <>
          <CarMap trip={data} />
          {data.now.position ? (
            <div>
              <Pill tone="good">{t("rideSeen")}</Pill>
            </div>
          ) : (
            <p>{t("rideUnseen")}</p>
          )}
          {data.now.arrivesAt && (
            <Facts
              rows={[
                [t("rideNextStop"), name(data.now.nextStop ?? data.to)],
                [t("rideKmLeft"), t("rideKm", { km: data.now.kmLeft ?? 0 })],
                [t("rideArrives"), time(data.now.arrivesAt)],
              ]}
            />
          )}
          <p className="text-sm text-muted">{t("rideOnlyDuring")}</p>
        </>
      ) : (
        <Waiting part error={isFetching ? undefined : error} retry={refetch} />
      )}
    </Panel>
  );
}
