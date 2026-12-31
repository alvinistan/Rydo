import { Button, Panel } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { api, EarningTable, MoveTable, payoutErrors, PayoutPill, PayoutSum, PayoutTrips, saveFile, tableFile, type TripEarning, useCompany, useDates, useMoney, useTripName, Waiting } from "@marketplace/web-core";
import { useQuery } from "@tanstack/react-query";
import { useTranslation } from "react-i18next";
import { Link, useParams } from "react-router";
import { NoCompany } from "./no-company";

const linkStyle = "inline-flex min-h-11 items-center font-semibold text-blue-dark underline";

const waitingFor = {
  TRIP_NOT_FINISHED: "earnTripOpen",
  MONEY_ON_THE_WAY: "earnOnWay",
  CASH_OPEN: "earnCashOpen",
  READY: "earnReady",
} as const satisfies Record<TripEarning["state"], MessageKey>;

export function EarningsPage() {
  const company = useCompany();
  if (company.data === undefined) return <Waiting error={company.error} retry={company.refetch} />;
  return company.data ? <Earnings /> : <NoCompany />;
}

function Earnings() {
  const { t } = useTranslation();
  const { day, dayOfWeek } = useDates();
  const money = useMoney();
  const { data, error, refetch } = useQuery({
    queryKey: ["earnings"],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/owner/earnings", { signal })).data,
  });
  if (!data) return <Waiting error={error} retry={refetch} own={payoutErrors} />;
  const expected = new Map(data.waiting.map((one) => [one.trip.tripId, one.expectedOn]));
  return (
    <div className="flex max-w-6xl flex-col gap-5">
      <h1 className="text-2xl font-bold">{t("earnTitle")}</h1>
      <Panel title={t("earnNext", { day: day(data.nextPayoutOn) })}>
        <p className="text-3xl font-bold">{money(data.nextAmount)}</p>
        {data.nextAmount < 0 && <p className="text-muted">{t("cashShort")}</p>}
        {data.broughtForward !== 0 && (
          <p>
            {t("earnBefore")}: {money(data.broughtForward)}
          </p>
        )}
        {data.bank && data.accountEndsWith ? (
          <div className="flex flex-wrap items-center gap-x-4">
            <p>{t("earnTo", { bank: data.bank, digits: data.accountEndsWith })}</p>
            <Link to="/bank-account" className={linkStyle}>
              {t("earnBankChange")}
            </Link>
          </div>
        ) : (
          <div>
            <p className="font-semibold text-orange-text">{t("earnNoBank")}</p>
            <Link to="/bank-account" className={linkStyle}>
              {t("earnBankLink")}
            </Link>
          </div>
        )}
        {data.payouts.some((payout) => payout.state === "RETURNED") && <p className="font-semibold text-danger">{t("earnReturnedHelp")}</p>}
      </Panel>
      <Panel title={t("earnWaiting")}>
        <p className="text-muted">{t("earnWaitingHelp")}</p>
        {data.waiting.length === 0 ? (
          <p>{t("earnNoneWaiting")}</p>
        ) : (
          <EarningTable
            trips={data.waiting.map((one) => one.trip)}
            last={{ head: "earnExpected", cell: (trip) => `${dayOfWeek(expected.get(trip.tripId) ?? data.nextPayoutOn)} · ${t(waitingFor[trip.state])}` }}
          />
        )}
      </Panel>
      <Panel title={t("earnEarlier")}>
        {data.payouts.length === 0 ? (
          <p className="text-muted">{t("earnNone")}</p>
        ) : (
          <MoveTable
            head={["earnDay", "earnAmount", "earnState", "earnStatement"]}
            rows={data.payouts.map((payout) => ({
              key: payout.id,
              cells: [
                day(payout.payoutOn),
                money(payout.amount),
                <PayoutPill key="state" payout={payout} />,
                <Link key="open" to={`/earnings/${payout.id}`} aria-label={`${t("earnOpen")}: ${t("earnOf", { day: day(payout.payoutOn) })}`} className={linkStyle}>
                  {t("earnOpen")}
                </Link>,
              ],
            }))}
          />
        )}
      </Panel>
    </div>
  );
}

export function StatementPage() {
  const { t } = useTranslation();
  const { day, dayTime } = useDates();
  const tripName = useTripName();
  const { id = "" } = useParams();
  const { data, error, refetch } = useQuery({
    queryKey: ["earnings", id],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/owner/earnings/{id}", { params: { path: { id } }, signal })).data,
    retry: false,
  });
  if (!data) return <Waiting error={error} retry={refetch} own={payoutErrors} />;
  const { payout, trips } = data;
  const download = () =>
    saveFile(
      tableFile([
        [t("earnTrip"), t("earnLeaves"), t("earnVan"), t("earnPaid"), t("earnCommission"), t("earnMoved"), t("earnCash"), t("earnYouGet")],
        ...trips.map((trip) => [tripName(trip), dayTime(trip.departsAt), trip.registrationNumber, trip.customers, -trip.commission, trip.moved, -trip.cash, trip.net]),
        [t("earnBefore"), "", "", "", "", "", "", payout.broughtForward],
        [t("earnAmount"), day(payout.payoutOn), "", payout.customers, -payout.commission, payout.moved, -payout.cash, payout.amount],
      ]),
      `payout-${payout.payoutOn}.csv`,
    );
  return (
    <div className="flex max-w-6xl flex-col gap-5">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <h1 className="text-2xl font-bold">{t("earnOf", { day: day(payout.payoutOn) })}</h1>
        <Button variant="outline" onClick={download}>
          {t("earnDownload")}
        </Button>
      </div>
      <Panel title={t("earnStatement")} action={<PayoutPill payout={payout} />}>
        <PayoutSum payout={payout} />
        {payout.cash > 0 && <p className="text-sm text-muted">{t("cashShort")}</p>}
        {payout.bank && payout.accountEndsWith && <p>{t("earnTo", { bank: payout.bank, digits: payout.accountEndsWith })}</p>}
        {payout.state === "RETURNED" && <p className="font-semibold text-danger">{t("earnReturnedHelp")}</p>}
      </Panel>
      <PayoutTrips trips={trips} />
    </div>
  );
}
