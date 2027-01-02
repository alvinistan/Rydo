import type { components } from "@marketplace/api-client";
import { Button, Card, cn, Facts } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { api, Failure, useDates, useMoney, Waiting } from "@marketplace/web-core";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import type { ReactNode } from "react";
import { useTranslation } from "react-i18next";
import { Link, Navigate, useNavigate, useParams } from "react-router";
import { type Booking, holdStates, useBooking } from "./api";
import { RouteLine } from "./route-line";

type Refund = components["schemas"]["Refund"];

const errors = {
  REFUND_CHANGED: "errorCancelChanged",
  ANSWER_MOVE_FIRST: "errorCancelMove",
  TOO_LATE_TO_CANCEL: "errorCancelLate",
  BOOKING_STATUS_WRONG: "errorCancelLate",
} as const satisfies Record<string, MessageKey>;

const reasons = {
  PASSENGER_CANCELLED: "refundCancelled",
  MOVE_REFUSED: "movedRefused",
  TRIP_CANCELLED: "refundCompany",
  PAID_TWICE: "refundTwice",
  PAID_TOO_LATE: "refundLate",
  WRONG_AMOUNT: "refundAmount",
  COMPLAINT: "refundComplaint",
  TEAM_CANCELLED: "refundTeam",
  PRICE_DIFFERENCE: "refundDifference",
  TOKEN_REFUNDED: "refundToken",
} as const satisfies Record<Refund["reason"], MessageKey>;

const states = {
  REQUESTED: "refundCheck",
  APPROVED: "refundOnWay",
  SENT: "refundOnWay",
  FAILED: "refundCheck",
  SUCCEEDED: "refundBack",
  REJECTED: "refundRefused",
} as const satisfies Record<Refund["status"], MessageKey>;

/** Shows what comes back before a paid booking is cancelled. */
export function CancelPage() {
  const { id = "" } = useParams();
  const queries = useQueryClient();
  const navigate = useNavigate();
  const { data: booking, error, isFetching, refetch } = useBooking(id);
  const cancel = useMutation({
    mutationFn: (refund: number) => api.POST("/api/v1/bookings/{id}/cancel", { params: { path: { id } }, body: { refund } }),
    onSuccess: () => navigate(`/bookings/${id}`, { replace: true }),
    onSettled: () => Promise.all([["booking", id], ["bookings"], ["tickets", id], ["refunds", id], ["hire-requests"]].map((queryKey) => queries.invalidateQueries({ queryKey }))),
  });
  if (!booking) return <Waiting error={isFetching ? undefined : error} retry={refetch} />;
  const terms = booking.cancellation;
  const cash = booking.paymentMethod === "CASH";
  if (!terms) return <Navigate to={`/bookings/${id}`} replace />;
  return <CancelQuestion booking={booking} terms={terms} cash={cash} error={cancel.error} busy={cancel.isPending} back={`/bookings/${id}`} onSure={() => cancel.mutate(terms.refund)} />;
}

type Ending = Pick<Booking, "reference" | "pickup" | "dropoff">;

/** The same question for vans and for shared cars. */
export function CancelQuestion({
  booking,
  terms,
  cash = false,
  error,
  busy,
  back,
  onSure,
}: {
  booking: Ending;
  terms: NonNullable<Booking["cancellation"]>;
  cash?: boolean;
  error: Error | null;
  busy: boolean;
  back: string;
  onSure: () => void;
}) {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const money = useMoney();
  return (
    <div className="mx-auto flex w-full max-w-2xl flex-col gap-5">
      <h1 className="text-2xl font-bold">{t("cancelTitle")}</h1>
      <Card className="flex flex-col gap-4">
        <RouteLine on={booking.pickup} off={booking.dropoff} />
        <p className="text-muted">{t("bookedReference", { reference: booking.reference })}</p>
      </Card>
      {cash ? (
        <Card>{t("cashNothing")}</Card>
      ) : (
        <Card className="flex flex-col gap-4">
          <Facts
            rows={[
              [t("movedPaid"), money(terms.refund + terms.fee)],
              [t("movedFee"), money(terms.fee)],
              [t("movedBack"), money(terms.refund)],
            ]}
          />
          <p className="text-sm text-muted">
            {t("cancelNow", { percent: terms.percent, time: dayTime(terms.until) })} {terms.refund > 0 && t("cancelBackTo")}
          </p>
        </Card>
      )}
      <p className="text-muted">{t("cancelGone")}</p>
      <Failure error={error} own={errors} />
      <div className="flex flex-wrap gap-3">
        <Button className="bg-danger hover:bg-danger/90" disabled={busy} onClick={onSure}>
          {cash ? t("cashCancel") : terms.refund > 0 ? t("cancelDo", { amount: money(terms.refund) }) : t("cancelDoNone")}
        </Button>
        <Button variant="outline" asChild>
          <Link to={back}>{t("cancelKeep")}</Link>
        </Button>
      </div>
    </div>
  );
}

/** What comes back after cancelling, from early to late. */
export function RefundSteps({ steps }: { steps: Booking["refundSteps"] }) {
  const { t } = useTranslation();
  const line = ({ hoursBefore: hours, percent }: Booking["refundSteps"][number]) => {
    if (hours === 0) return t(steps.length === 1 ? "refundStepAll" : "refundStepLast", { percent });
    return hours >= 48 && hours % 24 === 0 ? t("refundStepDays", { days: hours / 24, percent }) : t("refundStepHours", { hours, percent });
  };
  return (
    <div className="text-sm text-muted">
      <ul className="flex flex-col gap-1">
        {steps.map((step) => (
          <li key={step.hoursBefore}>{line(step)}</li>
        ))}
      </ul>
      <p className="mt-1">{t("refundStepNone")}</p>
    </div>
  );
}

/** A booking that has ended, with the way of the money. */
export function CancelledBooking({ booking }: { booking: Booking }) {
  const { t } = useTranslation();
  return (
    <div className="mx-auto flex w-full max-w-2xl flex-col gap-5">
      <h1 className="text-2xl font-bold">{t(booking.move?.answer === "REFUSED" ? "movedRefused" : booking.replacedBy ? "changeDone" : booking.ticketHold ? "holdHeld" : "mineCancelled")}</h1>
      <p className="font-semibold text-muted">{t("bookedReference", { reference: booking.reference })}</p>
      <Card>
        <RouteLine on={booking.pickup} off={booking.dropoff} />
      </Card>
      {booking.replacedBy && (
        <Card className="flex flex-col items-start gap-3">
          <p>{t("changeNew", { reference: booking.replacedBy.reference })}</p>
          <Button asChild>
            <Link to={`/bookings/${booking.replacedBy.id}`}>{t("changeNewShow")}</Link>
          </Button>
        </Card>
      )}
      {booking.ticketHold && !booking.replacedBy && (
        <Card className="flex flex-col items-start gap-3">
          <p>{t(holdStates[booking.ticketHold.status][0])}</p>
          <Button asChild>
            <Link to={`/tokens/${booking.ticketHold.token}`}>{t("holdShow")}</Link>
          </Button>
        </Card>
      )}
      <Refunds booking={booking.id} none={!booking.replacedBy && !booking.ticketHold && <p className="text-muted">{t("refundNone")}</p>} />
      <Button variant="outline" asChild>
        <Link to="/my-trips">{t("mineTitle")}</Link>
      </Button>
    </div>
  );
}

/** Every refund of a booking. */
export function Refunds({ booking, none, car = false }: { booking: string; none?: ReactNode; car?: boolean }) {
  const { data, error, isFetching, refetch } = useQuery({
    queryKey: ["refunds", booking],
    queryFn: async ({ signal }) =>
      (await api.GET(car ? "/api/v1/car-sharing/bookings/{id}/refunds" : "/api/v1/bookings/{id}/refunds", { params: { path: { id: booking } }, signal })).data ?? [],
    // The money is sent soon after a booking ends.
    refetchInterval: 30_000,
  });
  if (!data) return <Waiting part error={isFetching ? undefined : error} retry={refetch} />;
  if (data.length === 0) return none;
  return data.map((refund) => <RefundCard key={refund.id} refund={refund} car={car} only={data.length === 1} />);
}

function RefundCard({ refund, car, only }: { refund: Refund; car: boolean; only: boolean }) {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const money = useMoney();
  const { status, sentAt, finishedAt } = refund;
  const approved = status === "APPROVED" || status === "SENT" || status === "SUCCEEDED";
  const sent = status === "SENT" || status === "SUCCEEDED";
  return (
    <Card className="flex flex-col gap-5">
      <div>
        <h2 className="text-muted">
          {t(states[status])}
          {refund.extraCharge && ` · ${t("refundExtra")}`}
        </h2>
        <p className="text-3xl font-extrabold">{money(refund.amount)}</p>
      </div>
      <ol className="flex flex-col gap-4">
        <Step done title={t(car && refund.reason === "TRIP_CANCELLED" ? "refundOwner" : reasons[refund.reason])} note={dayTime(refund.createdAt)} />
        {status !== "REJECTED" && (
          <>
            <Step done={approved} title={t("refundApproved")} note={approved ? undefined : t("refundNotYet")} />
            <Step done={sent} title={t("refundSent")} note={sent && sentAt ? dayTime(sentAt) : t("refundNotYet")} />
            <Step done={status === "SUCCEEDED"} title={t("refundReceived")} note={status === "SUCCEEDED" && finishedAt ? dayTime(finishedAt) : t("refundDepends")} />
          </>
        )}
      </ol>
      {/* Of several refunds, or of a price difference, the rest is no fee. */}
      {only && refund.paid !== refund.amount && refund.reason !== "PRICE_DIFFERENCE" && (
        <Facts
          rows={[
            [t("movedPaid"), money(refund.paid)],
            [t("movedFee"), money(refund.paid - refund.amount)],
            [t("refundTitle"), money(refund.amount)],
          ]}
        />
      )}
      {refund.test && <p className="rounded-xl bg-orange/10 p-3 text-sm text-orange-text">{t("refundTest")}</p>}
    </Card>
  );
}

/** One line of what has happened to some money. */
export function Step({ done, title, note }: { done: boolean; title: string; note?: string | undefined }) {
  return (
    <li className="flex gap-3">
      <span aria-hidden className={cn("mt-1 flex size-5 shrink-0 items-center justify-center rounded-full border-2 text-xs", done ? "border-green-text bg-green-text text-white" : "border-line")}>
        {done && "✓"}
      </span>
      <span>
        <span className={cn("block font-semibold", !done && "text-muted")}>{title}</span>
        {note && <span className="block text-sm text-muted">{note}</span>}
      </span>
    </li>
  );
}
