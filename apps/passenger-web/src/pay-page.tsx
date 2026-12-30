import { Button, Card, Facts, MessagePage, Panel } from "@marketplace/design-system";
import { api, Failure, useMoney, Waiting } from "@marketplace/web-core";
import { useMutation, useQueryClient } from "@tanstack/react-query";
import { useEffect, useState } from "react";
import { useTranslation } from "react-i18next";
import { Link, Navigate, useNavigate, useParams } from "react-router";
import { type Booking, bookingErrors, TRANSFER_NOTICE, useBooking } from "./api";
import { RouteLine } from "./route-line";
import { Notice } from "./trip-page";

export function PayPage() {
  const { id = "" } = useParams();
  const { data, error, isFetching, refetch } = useBooking(id);
  if (!data) return <Waiting error={isFetching ? undefined : error} retry={refetch} />;
  if (data.status === "PENDING_PAYMENT" && data.heldUntil) return <Pay booking={data} heldUntil={data.heldUntil} />;
  if (data.status === "PENDING_PAYMENT" || data.status === "EXPIRED") return <TimeOver booking={data} />;
  return <Navigate to={data.status === "CANCELLED" ? "/my-trips" : `/bookings/${id}`} replace />;
}

function useSecondsLeft(until: string) {
  const left = () => Math.max(0, Math.ceil((new Date(until).getTime() - Date.now()) / 1000));
  const [seconds, setSeconds] = useState(left);
  useEffect(() => {
    const timer = setInterval(() => setSeconds(left()), 500);
    return () => clearInterval(timer);
  });
  return seconds;
}

function Pay({ booking, heldUntil }: { booking: Booking; heldUntil: string }) {
  const { t } = useTranslation();
  const money = useMoney();
  const go = useNavigate();
  const queries = useQueryClient();
  const seconds = useSecondsLeft(heldUntil);
  const [accepted, setAccepted] = useState(false);
  const fresh = () => Promise.all([queries.invalidateQueries({ queryKey: ["booking", booking.id] }), queries.invalidateQueries({ queryKey: ["bookings"] })]);
  const start = useMutation({
    mutationFn: async () => (await api.POST("/api/v1/payments/initialize", { body: { bookingId: booking.id, transferNotice: TRANSFER_NOTICE } })).data,
    onSuccess: (payment) => {
      if (payment?.checkoutUrl) window.location.assign(payment.checkoutUrl);
    },
  });
  const finish = useMutation({
    mutationFn: async ({ payment, paid }: { payment: string; paid: boolean }) =>
      (await api.POST("/api/v1/payments/{id}/test-result", { params: { path: { id: payment } }, body: { paid } })).data,
    onSuccess: async () => {
      start.reset();
      await fresh();
    },
  });
  const giveUp = useMutation({
    mutationFn: () => api.POST("/api/v1/bookings/{id}/cancel", { params: { path: { id: booking.id } } }),
    onSuccess: async () => {
      await go("/my-trips", { replace: true });
      await fresh();
    },
    onError: fresh,
  });
  if (seconds === 0 && !finish.isPending) return <TimeOver booking={booking} />;
  const payment = start.data;
  return (
    <div className="mx-auto flex w-full max-w-2xl flex-col gap-5">
      <h1 className="text-2xl font-bold">{t("payTitle")}</h1>
      <p role="timer" className="rounded-xl bg-orange/10 px-4 py-3 font-semibold text-orange-text">
        {t("payHeld", { time: `${Math.floor(seconds / 60)}:${String(seconds % 60).padStart(2, "0")}` })}
      </p>
      <Card>
        <RouteLine on={booking.pickup} off={booking.dropoff} />
      </Card>
      <Card className="flex flex-col gap-3">
        <Facts
          rows={[
            [t("payYourSeats"), booking.passengers.map((person) => person.seat).join(", ")],
            [t("payLine", { count: booking.passengers.length, price: money(booking.seatPrice) }), money(booking.fare)],
            [t("payTotal"), money(booking.fare)],
          ]}
        />
        <p className="text-sm text-muted">{t("payNoChange")}</p>
        <p className="text-sm text-muted">{t("tripCancelTerms", { hours: booking.freeCancellationHours, percent: booking.lateRefundPercent })}</p>
      </Card>
      {payment?.test ? (
        <Panel title={t("payTestTitle")}>
          <p>{t("payTestHelp")}</p>
          <div className="flex flex-wrap gap-3">
            <Button disabled={finish.isPending} onClick={() => finish.mutate({ payment: payment.id, paid: true })}>
              {t("payTestGood")}
            </Button>
            <Button variant="outline" disabled={finish.isPending} onClick={() => finish.mutate({ payment: payment.id, paid: false })}>
              {t("payTestBad")}
            </Button>
          </div>
        </Panel>
      ) : (
        <>
          <Notice />
          <label className="flex min-h-11 cursor-pointer items-center gap-3 font-semibold">
            <input type="checkbox" checked={accepted} onChange={(event) => setAccepted(event.target.checked)} className="size-6 shrink-0 accent-blue" />
            {t("noticeTick")}
          </label>
          <div aria-live="polite">{finish.data?.status === "FAILED" && <p className="font-medium text-danger">{t("payFailed")}</p>}</div>
          <Button disabled={!accepted || start.isPending} onClick={() => start.mutate()}>
            {accepted ? t("payButton", { amount: money(booking.fare) }) : t("payTick")}
          </Button>
        </>
      )}
      {finish.data?.status === "REFUND_PENDING" && <p role="alert" className="font-medium text-danger">{t("payTooLate")}</p>}
      <Failure error={start.error ?? finish.error ?? giveUp.error} own={bookingErrors} />
      <Button variant="outline" disabled={giveUp.isPending || finish.isPending} onClick={() => giveUp.mutate()}>
        {t("payGiveUp")}
      </Button>
    </div>
  );
}

function TimeOver({ booking }: { booking: Booking }) {
  const { t } = useTranslation();
  return (
    <MessagePage title={t("payOver")}>
      <p className="text-muted">{t("payOverHelp")}</p>
      <Button asChild>
        <Link to={`/trips/${booking.tripId}?people=${booking.passengers.length}`}>{t("payChooseAgain")}</Link>
      </Button>
    </MessagePage>
  );
}
