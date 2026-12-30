import { Button, Card, Facts, Pill, type PillTone } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { api, type Charge, chargeKinds, Failure, useDates, useMoney, Waiting } from "@marketplace/web-core";
import { useMutation, useQueryClient } from "@tanstack/react-query";
import { useTranslation } from "react-i18next";
import { Link, Navigate, useParams } from "react-router";
import { type Booking, useBooking, useCharges } from "../api";
import { TestPayment, usePayment } from "../payment";

const states = {
  PENDING_APPROVAL: ["extraWaiting", "wait"],
  APPROVED: ["extraApproved", "wait"],
  REJECTED: ["extraRejected", "plain"],
  WITHDRAWN: ["extraTakenBack", "plain"],
  PAID: ["extraPaid", "good"],
} as const satisfies Record<Charge["status"], [MessageKey, PillTone]>;

const errors = { CHARGE_DECIDED: "extraGone", CHARGE_NOT_PAYABLE: "extraGone", CHARGE_NOT_FOUND: "extraGone", PAYMENTS_NOT_AVAILABLE: "extraPayNotYet" } as const satisfies Record<string, MessageKey>;

const isOpen = (charge: Charge) => charge.status === "PENDING_APPROVAL" || charge.status === "APPROVED";

/** The extra charges of a hired van, as a part of the booking. */
export function Extras({ booking }: { booking: string }) {
  const { t } = useTranslation();
  const money = useMoney();
  const { data, error, isFetching, refetch } = useCharges(booking);
  if (!data) return <Waiting part error={isFetching ? undefined : error} retry={refetch} />;
  if (data.length === 0) return null;
  return (
    <Card className="flex flex-col gap-4">
      <h2 className="text-xl font-bold">{t("extraMany")}</h2>
      <ul className="flex flex-col gap-4">
        {data.map((charge) => (
          <li key={charge.id} className="flex flex-col items-start gap-2">
            <div className="flex w-full flex-wrap items-center justify-between gap-2">
              <span className="font-semibold">{`${t(chargeKinds[charge.type])}, ${money(charge.amount)}`}</span>
              <Pill tone={states[charge.status][1]}>{t(states[charge.status][0])}</Pill>
            </div>
            <p className="wrap-anywhere text-muted">{charge.note}</p>
            {isOpen(charge) && (
              <Button asChild>
                <Link to={`/bookings/${booking}/extras/${charge.id}`}>{t(charge.status === "APPROVED" ? "minePay" : "extraLook")}</Link>
              </Button>
            )}
          </li>
        ))}
      </ul>
    </Card>
  );
}

/** One extra charge: approve it or not, and then pay it. */
export function ExtraPage() {
  const { id = "", chargeId } = useParams();
  const booking = useBooking(id);
  const charges = useCharges(id);
  const failed = booking.error ?? charges.error;
  if (!booking.data || !charges.data) {
    return <Waiting error={booking.isFetching || charges.isFetching ? undefined : failed} retry={() => Promise.all([booking.refetch(), charges.refetch()])} />;
  }
  const charge = charges.data.find((one) => one.id === chargeId);
  if (!charge) return <Navigate to={`/bookings/${id}`} replace />;
  const earlier = charges.data.filter((one) => one !== charge && (one.status === "APPROVED" || one.status === "PAID")).reduce((sum, one) => sum + one.amount, 0);
  return <Extra key={charge.id} booking={booking.data} charge={charge} earlier={earlier} />;
}

function Extra({ booking, charge, earlier }: { booking: Booking; charge: Charge; earlier: number }) {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const money = useMoney();
  const queries = useQueryClient();
  const fresh = () => queries.invalidateQueries({ queryKey: ["charges", booking.id] });
  const decide = useMutation({
    mutationFn: (agreed: boolean) => api.POST(agreed ? "/api/v1/additional-charges/{id}/approve" : "/api/v1/additional-charges/{id}/reject", { params: { path: { id: charge.id } } }),
    onSettled: fresh,
  });
  const { start, finish } = usePayment({ bookingId: booking.id, chargeId: charge.id }, fresh);
  const payment = start.data;
  const [state, tone] = states[charge.status];
  return (
    <div className="mx-auto flex w-full max-w-2xl flex-col gap-5">
      <h1 className="text-2xl font-bold">{t("extraTitle")}</h1>
      <div className="flex flex-col items-start gap-1">
        <span className="text-muted">{t("extraAsks", { company: booking.company })}</span>
        <span className="text-4xl font-bold">{money(charge.amount)}</span>
        <span className="font-semibold">{t(chargeKinds[charge.type])}</span>
        <span className="wrap-anywhere">{charge.note}</span>
        <span role="status">
          <Pill tone={tone}>{t(state)}</Pill>
        </span>
      </div>
      <Card className="flex flex-col gap-3">
        <Facts
          rows={[
            [t("leadWhen"), dayTime(booking.departsAt)],
            [t("extraAgreed"), money(booking.fare)],
            [t("extraEarlier"), earlier > 0 ? money(earlier) : undefined],
            [t("extraThis"), money(charge.amount)],
            [t("extraTotal"), isOpen(charge) || charge.status === "PAID" ? money(booking.fare + earlier + charge.amount) : undefined],
          ]}
        />
      </Card>
      {charge.status === "PENDING_APPROVAL" && (
        <>
          <p className="text-sm text-muted">{t("extraRule")}</p>
          <div className="flex flex-wrap gap-3">
            <Button disabled={decide.isPending} onClick={() => decide.mutate(true)}>
              {t("extraApprove", { amount: money(charge.amount) })}
            </Button>
            <Button variant="outline" disabled={decide.isPending} onClick={() => decide.mutate(false)}>
              {t("extraReject")}
            </Button>
          </div>
        </>
      )}
      {charge.status === "APPROVED" &&
        (payment?.test ? (
          <TestPayment id={payment.id} finish={finish} />
        ) : (
          <Button disabled={start.isPending} onClick={() => start.mutate()}>
            {t("payButton", { amount: money(charge.amount) })}
          </Button>
        ))}
      <div aria-live="polite">{finish.data?.status === "FAILED" && <p className="font-medium text-danger">{t("payFailed")}</p>}</div>
      {finish.data?.status === "REFUND_PENDING" && <p role="alert" className="font-medium text-danger">{t("extraRefund")}</p>}
      <Failure error={decide.error ?? start.error ?? finish.error} own={errors} />
      <Button variant="outline" asChild>
        <Link to={`/bookings/${booking.id}`}>{t("bookedReference", { reference: booking.reference })}</Link>
      </Button>
    </div>
  );
}
