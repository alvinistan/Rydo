import type { components } from "@marketplace/api-client";
import { Facts, Panel } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { api, useDates, useMoney, usePlaceName, Waiting } from "@marketplace/web-core";
import { useQuery } from "@tanstack/react-query";
import { useTranslation } from "react-i18next";
import { Link, useParams } from "react-router";
import { CarActions, CarPassenger } from "../booking-desk/car-parts";
import { History } from "../booking-desk/booking-page";
import { BookingPill } from "./bookings-page";
import { linkStyle } from "./desk";

type Entry = components["schemas"]["CarRecordEntry"];

const errors = { FORBIDDEN: "errorAdminOnly", BOOKING_NOT_FOUND: "errorMoneyNone" } as const;

const steps = {
  SEATS_HELD: "deskDidHold",
  PAID: "deskDidPay",
  NOT_PAID: "deskDidNotPay",
  CANCELLED: "deskDidCancel",
  TRAVELLED: "deskDidTravel",
  NOT_THERE: "deskDidMiss",
  COMMISSION: "deskDidCommission",
  EARNING: "deskDidEarn",
  MONEY_BACK: "deskDidRefund",
  COMPLAINT_PAID: "deskDidComplaint",
  COMMISSION_BACK: "deskDidLessCommission",
  EARNING_BACK: "deskDidLessEarn",
} as const satisfies Record<Entry["what"], MessageKey>;

const people = { PASSENGER: "bookingsWho", OWNER: "shareCarOwner", TEAM: "deskTeam", SYSTEM: "auditSystem" } as const satisfies Record<Entry["who"], MessageKey>;

/** Everything that happened to one booking of a shared car, with its money. */
export function RecordPage() {
  const { t } = useTranslation();
  const { day, dayTime } = useDates();
  const { name } = usePlaceName();
  const money = useMoney();
  const { reference = "" } = useParams();
  const { data, error, refetch } = useQuery({
    queryKey: ["car-bookings", "record", reference],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/admin/car-sharing/bookings/{reference}", { params: { path: { reference } }, signal })).data,
    retry: false,
  });
  if (!data) return <Waiting error={error} retry={refetch} own={errors} />;
  const { booking, payout } = data;
  return (
    <div className="flex max-w-4xl flex-col gap-5">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <h1 className="text-2xl font-bold">{t("deskRecord", { reference: booking.reference })}</h1>
        <BookingPill status={booking.status} />
      </div>
      <Panel title={t("findTitle", { from: name(booking.from), to: name(booking.to) })}>
        <Facts
          rows={[
            [t("tripLeavesColumn"), dayTime(booking.departsAt)],
            [t("tripReference"), data.tripReference],
            ...(booking.passenger ? [[t("bookingsWho"), booking.passenger] as [string, string]] : []),
            [t("tripSeats"), String(booking.seats)],
            [t("findPrice"), money(booking.seatPrice)],
          ]}
        />
        <Link to={`/car-owners/${data.ownerId}`} className={`${linkStyle} self-start`}>
          {booking.owner}
        </Link>
      </Panel>
      <CarPassenger reference={booking.reference} />
      <CarActions reference={booking.reference} />
      <Panel title={t("deskSteps")}>
        <ol className="flex flex-col divide-y divide-line">
          {data.steps.map((step, index) => (
            // Two steps can happen at the same moment.
            <li key={index} className="flex flex-wrap items-baseline justify-between gap-x-4 gap-y-1 py-3 first:pt-0 last:pb-0">
              <span className="flex min-w-0 flex-1 basis-60 flex-col">
                <span className="font-semibold">{t(steps[step.what], { percent: data.commissionPercent })}</span>
                <span className="text-sm text-muted">{[dayTime(step.at), t(people[step.who]), step.name].filter(Boolean).join(" · ")}</span>
              </span>
              {step.amount !== undefined && <span className="font-semibold whitespace-nowrap">{money(step.amount)}</span>}
            </li>
          ))}
        </ol>
        <p className="text-sm text-muted">{t("deskFixed")}</p>
      </Panel>
      {data.money && (
        <Panel title={t("deskMoney")}>
          <Facts
            rows={[
              [t("deskPaid"), money(data.money.paid)],
              [t("deskFee"), money(data.money.fee)],
              [t("earnCommission"), money(data.money.commission)],
              [t("deskOwnerGets"), money(data.money.ownerGets)],
              ...(data.money.platformPaid > 0 ? [[t("deskPlatformPaid"), money(data.money.platformPaid)] as [string, string]] : []),
            ]}
          />
          {payout ? (
            <Link to={`/payouts/${payout.id}`} className={`${linkStyle} self-start`}>
              {t(payout.paid ? "deskPayoutPaid" : "deskPayoutOn", { day: day(payout.on) })}
            </Link>
          ) : (
            <p className="text-muted">{t("deskPayoutNone")}</p>
          )}
          <p className="text-sm text-muted">{t("deskPriceLock")}</p>
        </Panel>
      )}
      <History reference={booking.reference} />
    </div>
  );
}
