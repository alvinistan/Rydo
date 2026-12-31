import type { components } from "@marketplace/api-client";
import { Card, Panel } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { type Payout, payoutErrors, PayoutPill, PayoutSum, type TripEarning, useDates, useMoney, useTripName, Waiting } from "@marketplace/web-core";
import { useTranslation } from "react-i18next";
import { Link, useParams } from "react-router";
import { Step } from "../refunds";
import { rideErrors } from "./rides";
import { useCarPayout, useCarPayouts } from "./use-rides";

const linkStyle = "inline-flex min-h-11 items-center self-start font-semibold text-blue-dark underline";
const errors = { ...rideErrors, ...payoutErrors };

export const waitsFor = {
  TRIP_NOT_FINISHED: "earnTripOpen",
  MONEY_ON_THE_WAY: "earnOnWay",
  // Nobody pays for a shared car in cash.
  CASH_OPEN: "earnCashOpen",
  READY: "earnReady",
} as const satisfies Record<TripEarning["state"], MessageKey>;

/** What the next payout would be now, and where it goes. */
export function NextPayout({ next }: { next: components["schemas"]["CompanyEarnings"] }) {
  const { t } = useTranslation();
  const { day, dayOf } = useDates();
  const money = useMoney();
  return (
    <Panel title={t("earnNext", { day: day(next.nextPayoutOn) })}>
      <p className="text-3xl font-bold">{money(next.nextAmount)}</p>
      {next.heldSince && <p className="font-semibold text-orange-text">{t("payHeldNote", { day: dayOf(next.heldSince) })}</p>}
      {next.broughtForward !== 0 && (
        <p>
          {t("earnBefore")}: {money(next.broughtForward)}
        </p>
      )}
      <p className="text-muted">{t("earnWaitingHelp")}</p>
      {next.bank && next.accountEndsWith ? (
        <p>{t("earnTo", { bank: next.bank, digits: next.accountEndsWith })}</p>
      ) : (
        <>
          <p className="font-semibold text-orange-text">{t("earnNoBank")}</p>
          <Link to="/share-your-car/licence" className={linkStyle}>
            {t("earnBankLink")}
          </Link>
        </>
      )}
    </Panel>
  );
}

/** How far a payout is. */
function Way({ payout }: { payout: Payout }) {
  const { t } = useTranslation();
  const { day, dayTime } = useDates();
  const money = useMoney();
  const paid = payout.state === "PAID";
  return (
    <ol className="flex flex-col gap-4">
      <Step done title={t("rideDone")} />
      <Step done title={t("earnCommission")} note={money(payout.commission)} />
      <Step done={paid || payout.state === "SENT"} title={t("refundSent")} note={day(payout.payoutOn)} />
      <Step done={paid} title={t("payDone")} note={payout.paidAt ? dayTime(payout.paidAt) : t("refundDepends")} />
    </ol>
  );
}

export function PayoutsPage() {
  const { t } = useTranslation();
  const { day } = useDates();
  const money = useMoney();
  const { data, error, refetch } = useCarPayouts();
  if (!data) return <Waiting error={error} retry={refetch} own={errors} />;
  return (
    <div className="flex max-w-3xl flex-col gap-5">
      <h1 className="text-2xl font-bold">{t("earnEarlier")}</h1>
      <NextPayout next={data} />
      {data.payouts.some((payout) => payout.state === "RETURNED") && <p className="font-semibold text-danger">{t("earnReturnedHelp")}</p>}
      {data.payouts.length === 0 && <p className="text-muted">{t("earnNone")}</p>}
      {data.payouts.map((payout) => (
        <Link key={payout.id} to={`/share-your-car/payouts/${payout.id}`} aria-label={t("earnOf", { day: day(payout.payoutOn) })}>
          <Card className="flex flex-wrap items-center justify-between gap-2 p-4 hover:border-blue">
            <span className="font-bold">{day(payout.payoutOn)}</span>
            <PayoutPill payout={payout} />
            <span className="text-xl font-bold">{money(payout.amount)}</span>
          </Card>
        </Link>
      ))}
      <Link to="/share-your-car/licence" className={linkStyle}>
        {t("earnBankChange")}
      </Link>
      <Link to="/share-your-car/earnings" className={linkStyle}>
        {t("rideEarnTitle")}
      </Link>
    </div>
  );
}

/** One statement with its trips. */
export function PayoutPage() {
  const { t } = useTranslation();
  const { day, dayTime } = useDates();
  const money = useMoney();
  const tripName = useTripName();
  const { id = "" } = useParams();
  const { data, error, refetch } = useCarPayout(id);
  if (!data) return <Waiting error={error} retry={refetch} own={errors} />;
  const { payout, trips } = data;
  return (
    <div className="flex max-w-3xl flex-col gap-5">
      <h1 className="text-2xl font-bold">{t("earnOf", { day: day(payout.payoutOn) })}</h1>
      <Panel title={t("earnStatement")} action={<PayoutPill payout={payout} />}>
        <PayoutSum payout={payout} />
        {payout.bank && payout.accountEndsWith && <p>{t("earnTo", { bank: payout.bank, digits: payout.accountEndsWith })}</p>}
        {payout.state === "RETURNED" && <p className="font-semibold text-danger">{t("earnReturnedHelp")}</p>}
      </Panel>
      {payout.state !== "NEXT_TIME" && (
        <Card>
          <Way payout={payout} />
        </Card>
      )}
      <h2 className="text-xl font-bold">{t("earnTrips")}</h2>
      {trips.map((trip) => (
        <Link key={trip.tripId} to={`/share-your-car/trips/${trip.tripId}`}>
          <Card className="flex flex-col gap-1.5 p-4 hover:border-blue">
            <span className="flex flex-wrap items-center justify-between gap-2">
              <span className="font-bold">{dayTime(trip.departsAt)}</span>
              <span className="text-xl font-bold">{money(trip.net)}</span>
            </span>
            <span>
              {tripName(trip)} · {trip.registrationNumber}
            </span>
            <span className="text-muted">
              {t("earnPaid")}: {money(trip.customers)} · {t("earnCommission")}: {money(trip.commission)}
            </span>
          </Card>
        </Link>
      ))}
      <Link to="/share-your-car/payouts" className={linkStyle}>
        {t("rideEarnAll")}
      </Link>
    </div>
  );
}
