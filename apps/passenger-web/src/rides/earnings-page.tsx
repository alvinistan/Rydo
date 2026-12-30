import { Card, Facts, Pill } from "@marketplace/design-system";
import { useDates, useMoney, usePlaceName, Waiting } from "@marketplace/web-core";
import { useTranslation } from "react-i18next";
import { Link } from "react-router";
import { rideErrors } from "./rides";
import { useCarEarnings } from "./use-rides";

/** What the shared trips of an owner bring after the commission. */
export function EarningsPage() {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const { name } = usePlaceName();
  const money = useMoney();
  const { data, error, refetch } = useCarEarnings();
  if (!data) return <Waiting error={error} retry={refetch} own={rideErrors} />;
  return (
    <div className="flex max-w-3xl flex-col gap-5">
      <h1 className="text-2xl font-bold">{t("earnTitle")}</h1>
      <Card>
        <Facts
          rows={[
            [t("earnComing"), money(data.coming)],
            [t("earnDone"), money(data.earned)],
          ]}
        />
      </Card>
      <p className="rounded-2xl bg-orange/10 p-4 text-orange-text">{t("earnPayoutsLater")}</p>
      <h2 className="text-xl font-bold">{t("earnTrips")}</h2>
      {data.trips.length === 0 && <p className="text-muted">{t("earnNone")}</p>}
      {data.trips.map((trip) => (
        <Link key={trip.tripId} to={`/share-your-car/trips/${trip.tripId}`}>
          <Card className="flex flex-col gap-1.5 p-4 hover:border-blue">
            <span className="flex flex-wrap items-center justify-between gap-2">
              <span className="font-bold">{dayTime(trip.departsAt)}</span>
              <span className="text-xl font-bold">{money(trip.earns)}</span>
            </span>
            <span className="flex flex-wrap items-center justify-between gap-2">
              {t("findTitle", { from: name(trip.from), to: name(trip.to) })}
              {trip.status === "CANCELLED" && <Pill tone="bad">{t("tripCancelled")}</Pill>}
              {trip.status === "COMPLETED" && <Pill tone="plain">{t("tripFinished")}</Pill>}
            </span>
            <span className="text-muted">{t("earnLine", { seats: trip.seats, fares: money(trip.fares), commission: money(trip.commission) })}</span>
          </Card>
        </Link>
      ))}
      <p className="text-sm text-muted">{t("earnApart")}</p>
      <Link to="/share-your-car/trips" className="inline-flex min-h-11 items-center self-start font-semibold text-blue-dark underline">
        {t("rideMine")}
      </Link>
    </div>
  );
}
