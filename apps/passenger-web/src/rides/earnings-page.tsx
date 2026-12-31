import { Card, Facts, Pill } from "@marketplace/design-system";
import { useDates, useMoney, usePlaceName, Waiting } from "@marketplace/web-core";
import { useTranslation } from "react-i18next";
import { Link } from "react-router";
import { rideErrors } from "./rides";
import { NextPayout, waitsFor } from "./payout-pages";
import { useCarEarnings, useCarPayouts } from "./use-rides";

/** What the shared trips of an owner bring after the commission. */
export function EarningsPage() {
  const { t } = useTranslation();
  const { dayTime, day } = useDates();
  const { name } = usePlaceName();
  const money = useMoney();
  const { data, error, refetch } = useCarEarnings();
  const payouts = useCarPayouts();
  if (!data || !payouts.data) return <Waiting error={error ?? payouts.error} retry={() => Promise.all([refetch(), payouts.refetch()])} own={rideErrors} />;
  const waiting = new Map(payouts.data.waiting.map((one) => [one.trip.tripId, one]));
  return (
    <div className="flex max-w-3xl flex-col gap-5">
      <h1 className="text-2xl font-bold">{t("rideEarnTitle")}</h1>
      <NextPayout next={payouts.data} />
      <Card>
        <Facts
          rows={[
            [t("rideEarnComing"), money(data.coming)],
            [t("rideEarnDone"), money(data.earned)],
          ]}
        />
      </Card>
      <Link to="/share-your-car/payouts" className="inline-flex min-h-11 items-center self-start font-semibold text-blue-dark underline">
        {t("rideEarnAll")}
      </Link>
      <h2 className="text-xl font-bold">{t("rideEarnTrips")}</h2>
      {data.trips.length === 0 && <p className="text-muted">{t("rideEarnNone")}</p>}
      {data.trips.map((trip) => {
        const open = waiting.get(trip.tripId);
        return (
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
              <span className="text-muted">{t("rideEarnLine", { seats: trip.seats, fares: money(trip.fares), commission: money(trip.commission) })}</span>
              {open && (
                <span className="text-muted">
                  {t("earnExpected")}: {day(open.expectedOn)} · {t(waitsFor[open.trip.state])}
                </span>
              )}
            </Card>
          </Link>
        );
      })}
      <p className="text-sm text-muted">{t("rideEarnApart")}</p>
      <Link to="/share-your-car/trips" className="inline-flex min-h-11 items-center self-start font-semibold text-blue-dark underline">
        {t("rideMine")}
      </Link>
    </div>
  );
}
