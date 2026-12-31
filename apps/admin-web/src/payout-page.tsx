import { Panel } from "@marketplace/design-system";
import { api, payoutErrors, PayoutPill, PayoutSum, PayoutTrips, useDates, Waiting } from "@marketplace/web-core";
import { useQuery } from "@tanstack/react-query";
import { useTranslation } from "react-i18next";
import { Link, useParams } from "react-router";
import { PayoutActions, usePayoutBoard } from "./payouts-page";

/** One statement as the company or car owner sees it, with what an admin can do about it. */
export function PayoutPage() {
  const { t } = useTranslation();
  const { day } = useDates();
  const { id = "" } = useParams();
  const detail = useQuery({
    queryKey: ["payouts", id],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/admin/payouts/{id}", { params: { path: { id } }, signal })).data,
    retry: false,
  });
  const board = usePayoutBoard(detail.data?.payout.service);
  if (!detail.data || !board.data) return <Waiting error={detail.error ?? board.error} retry={() => Promise.all([detail.refetch(), board.refetch()])} own={payoutErrors} />;
  const { payout, trips } = detail.data;
  const one = board.data.payouts.find((other) => other.payout.id === id);
  return (
    <div className="flex max-w-6xl flex-col gap-5">
      <h1 className="text-2xl font-bold">{one?.company}</h1>
      <Panel title={t("earnOf", { day: day(payout.payoutOn) })} action={<PayoutPill payout={payout} paid="payReceived" />}>
        <PayoutSum payout={payout} cash="payoutCash" />
        {payout.bank && payout.accountEndsWith && <p>{t("earnTo", { bank: payout.bank, digits: payout.accountEndsWith })}</p>}
        {one && (
          <Link to={`/${payout.service === "VAN" ? "companies" : "car-owners"}/${one.companyId}`} className="inline-flex min-h-11 items-center self-start font-semibold text-blue-dark underline">
            {one.company}
          </Link>
        )}
        {one && <PayoutActions one={one} />}
      </Panel>
      <PayoutTrips trips={trips} cash="payoutCash" cars={payout.service === "CAR_SHARING"} />
    </div>
  );
}
