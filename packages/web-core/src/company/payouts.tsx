import type { components } from "@marketplace/api-client";
import { Facts, Panel, Pill, type PillTone } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { useTranslation } from "react-i18next";
import { useDates, useMoney } from "../dates";
import { usePlaceName } from "../place-field";
import { MoveTable } from "./move";

export type Payout = components["schemas"]["Payout"];
export type TripEarning = components["schemas"]["TripEarning"];

export const payoutErrors = {
  PAYOUT_NOT_FOUND: "errorPayoutNone",
  PAYOUT_FILE_NOT_FOUND: "errorPayoutNone",
  PAYOUT_STATUS_WRONG: "errorPayoutState",
  NOTHING_TO_SEND: "payoutNoneReady",
  NO_BANK_ACCOUNT: "errorPayoutNoBank",
  FORBIDDEN: "errorAdminOnly",
} as const satisfies Record<string, MessageKey>;

const states = {
  TO_APPROVE: ["payToApprove", "wait"],
  NO_ACCOUNT: ["payNoAccount", "wait"],
  READY: ["earnReady", "plain"],
  SENT: ["paySent", "plain"],
  PAID: ["payDone", "good"],
  RETURNED: ["payReturned", "bad"],
  NEXT_TIME: ["payNextTime", "plain"],
  ON_HOLD: ["payOnHold", "wait"],
} as const satisfies Record<Payout["state"], [MessageKey, PillTone]>;

/** @param paid the text for a finished payout, because the bank is not that of the reader on every page */
export function PayoutPill({ payout, paid }: { payout: Payout; paid?: MessageKey }) {
  const { t } = useTranslation();
  const [text, tone] = states[payout.state];
  if (payout.state === "NEXT_TIME" && payout.amount === 0) return <Pill tone="plain">{t("payNothing")}</Pill>;
  return <Pill tone={tone}>{t(payout.state === "PAID" && paid ? paid : text)}</Pill>;
}

/** From what the passengers paid to what goes to the bank. */
export function PayoutSum({ payout, cash = "earnCash" }: { payout: Payout; /** What to call the cash, which the reader does not have on every page. */ cash?: MessageKey }) {
  const { t } = useTranslation();
  const money = useMoney();
  return (
    <Facts
      rows={[
        [t("earnPaid"), money(payout.customers)],
        [t("earnCommission"), money(-payout.commission)],
        [t("earnMoved"), payout.moved === 0 ? undefined : money(payout.moved)],
        [t(cash), payout.cash === 0 ? undefined : money(-payout.cash)],
        [t("earnBefore"), payout.broughtForward === 0 ? undefined : money(payout.broughtForward)],
        [t("earnAmount"), money(payout.amount)],
        [t("earnReference"), payout.reference],
      ]}
    />
  );
}

export function useTripName() {
  const { name } = usePlaceName();
  return (trip: TripEarning) => `${name(trip.from)} – ${name(trip.to)}`;
}

export function EarningTable({ trips, cash = "earnCash", cars = false, last }: { trips: TripEarning[]; cash?: MessageKey | undefined; /** Of Car Sharing, where nobody is moved. */ cars?: boolean | undefined; /** One more column, such as when the money is expected. */ last?: { head: MessageKey; cell: (trip: TripEarning) => string } }) {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const money = useMoney();
  const tripName = useTripName();
  // Only where an admin allows cash
  const inCash = trips.some((trip) => trip.cash !== 0);
  return (
    <MoveTable
      head={["earnTrip", cars ? "rideCar" : "earnVan", "earnPaid", "earnCommission", ...(cars ? [] : (["earnMoved"] as const)), ...(inCash ? [cash] : []), "earnYouGet", ...(last ? [last.head] : [])]}
      rows={trips.map((trip) => ({
        key: trip.tripId,
        cells: [
          <span key="trip" className="flex flex-col">
            <span className="font-semibold">{tripName(trip)}</span>
            <span className="text-sm text-muted">{dayTime(trip.departsAt)}</span>
            {trip.complaints > 0 && <span className="text-sm">{t("earnComplaints", { amount: money(trip.complaints) })}</span>}
          </span>,
          trip.registrationNumber,
          money(trip.customers),
          money(-trip.commission),
          ...(cars ? [] : [money(trip.moved)]),
          ...(inCash ? [money(-trip.cash)] : []),
          <strong key="net">{money(trip.net)}</strong>,
          ...(last ? [last.cell(trip)] : []),
        ],
      }))}
    />
  );
}

export function PayoutTrips({ trips, cash, cars }: { trips: TripEarning[]; cash?: MessageKey; cars?: boolean }) {
  const { t } = useTranslation();
  return (
    <Panel title={t("earnTrips")}>
      <EarningTable trips={trips} cash={cash} cars={cars} />
    </Panel>
  );
}
