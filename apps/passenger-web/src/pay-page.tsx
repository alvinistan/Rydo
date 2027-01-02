import { Button, Card, Facts, MessagePage } from "@marketplace/design-system";
import { api, Failure, useMoney, Waiting } from "@marketplace/web-core";
import { useMutation, useQueryClient } from "@tanstack/react-query";
import { useEffect, useState } from "react";
import { useTranslation } from "react-i18next";
import { Link, Navigate, useNavigate, useParams } from "react-router";
import { type Booking, bookingErrors, TRANSFER_NOTICE, useBooking } from "./api";
import { TestPayment, usePayment } from "./payment";
import { RouteLine } from "./route-line";
import { Notice } from "./trip-page";
import { RefundSteps } from "./refunds";

export function PayPage() {
  const { id = "" } = useParams();
  const { data, error, isFetching, refetch } = useBooking(id);
  if (!data) return <Waiting error={isFetching ? undefined : error} retry={refetch} />;
  if (data.status === "PENDING_PAYMENT" && data.heldUntil) return <Pay booking={data} heldUntil={data.heldUntil} />;
  if (data.status === "PENDING_PAYMENT" || data.status === "EXPIRED") return <TimeOver booking={data} />;
  return <Navigate to={data.status === "CANCELLED" ? "/my-trips" : `/bookings/${id}`} replace />;
}

export function useSecondsLeft(until: string) {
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
  const van = booking.type === "WHOLE_VEHICLE";
  // The notice is about being moved to another van, which happens only to single seats.
  const [accepted, setAccepted] = useState(van);
  const [inCash, setInCash] = useState(false);
  const cash = inCash && booking.cashPossible;
  const fresh = () => Promise.all([queries.invalidateQueries({ queryKey: ["booking", booking.id] }), queries.invalidateQueries({ queryKey: ["bookings"] }), queries.invalidateQueries({ queryKey: ["hire-requests"] })]);
  const notice = { ...(!van && { transferNotice: TRANSFER_NOTICE }) };
  const { start, finish } = usePayment({ bookingId: booking.id, ...notice }, fresh);
  const agree = useMutation({
    mutationFn: () => api.POST("/api/v1/bookings/{id}/cash", { params: { path: { id: booking.id } }, body: notice }),
    onSuccess: async () => {
      await go(`/bookings/${booking.id}`, { replace: true });
      await fresh();
    },
    onError: fresh,
  });
  const giveUp = useMutation({
    mutationFn: () => api.POST("/api/v1/bookings/{id}/cancel", { params: { path: { id: booking.id } } }),
    onSuccess: async () => {
      await go("/my-trips", { replace: true });
      await fresh();
    },
    onError: fresh,
  });
  if (seconds === 0 && !finish.isPending && !agree.isPending) return <TimeOver booking={booking} />;
  const payment = start.data;
  const due = booking.due ?? booking.fare;
  return (
    <div className="mx-auto flex w-full max-w-2xl flex-col gap-5">
      <h1 className="text-2xl font-bold">{t("payTitle")}</h1>
      <p role="timer" className="rounded-xl bg-orange/10 px-4 py-3 font-semibold text-orange-text">
        {t(van ? "hireHeld" : "payHeld", { time: `${Math.floor(seconds / 60)}:${String(seconds % 60).padStart(2, "0")}` })}
      </p>
      <Card>
        <RouteLine on={booking.pickup} off={booking.dropoff} />
      </Card>
      <Card className="flex flex-col gap-3">
        <Facts
          rows={[
            van
              ? [t("hireVan"), t("hirePeople", { count: booking.passengerCount })]
              : [t("payYourSeats"), booking.passengers.map((person) => person.seat).join(", ")],
            [van ? booking.vehicle : t("payLine", { count: booking.passengers.length, price: money(booking.seatPrice ?? 0) }), money(booking.fare)],
            [t("changeCredit"), booking.credit === undefined ? undefined : money(booking.credit)],
            [t("payTotal"), money(due)],
          ]}
        />
        {booking.replaces && <p className="text-sm font-semibold">{t("changeKeepOld")}</p>}
        {booking.cashPossible && <p className="text-sm text-muted">{t("cashSame")}</p>}
        <p className="text-sm text-muted">{t("payNoChange")}</p>
        {!cash && <RefundSteps steps={booking.refundSteps} />}
      </Card>
      {payment?.test ? (
        <TestPayment id={payment.id} finish={finish} />
      ) : (
        <>
          {booking.cashPossible && (
            <fieldset className="flex flex-col gap-3">
              <legend className="mb-3 text-xl font-bold">{t("cashHow")}</legend>
              <Way checked={!cash} title={t("cashOnline")} onChoose={() => setInCash(false)} />
              <Way checked={cash} title={t("cashDriver")} note={t("cashWhen", { amount: money(booking.fare) })} onChoose={() => setInCash(true)} />
            </fieldset>
          )}
          {!van && (
            <>
              <Notice />
              <label className="flex min-h-11 cursor-pointer items-center gap-3 font-semibold">
                <input type="checkbox" checked={accepted} onChange={(event) => setAccepted(event.target.checked)} className="size-6 shrink-0 accent-blue" />
                {t("noticeTick")}
              </label>
            </>
          )}
          <div aria-live="polite">{finish.data?.status === "FAILED" && <p className="font-medium text-danger">{t("payFailed")}</p>}</div>
          {cash ? (
            <Button disabled={!accepted || agree.isPending} onClick={() => agree.mutate()}>
              {t(!accepted ? "cashTick" : van ? "cashBookVan" : "cashBook")}
            </Button>
          ) : (
            <Button disabled={!accepted || start.isPending} onClick={() => start.mutate()}>
              {accepted ? t("payButton", { amount: money(due) }) : t("payTick")}
            </Button>
          )}
        </>
      )}
      {finish.data?.status === "REFUND_PENDING" && <p role="alert" className="font-medium text-danger">{t("payTooLate")}</p>}
      <Failure error={(cash ? agree.error : start.error) ?? finish.error ?? giveUp.error} own={van ? { ...bookingErrors, PAYMENTS_NOT_AVAILABLE: "hirePayNotYet" } : bookingErrors} />
      <Button variant="outline" disabled={giveUp.isPending || finish.isPending || agree.isPending} onClick={() => giveUp.mutate()}>
        {t(van ? "hireGiveUp" : "payGiveUp")}
      </Button>
    </div>
  );
}

function Way({ checked, title, note, onChoose }: { checked: boolean; title: string; note?: string; onChoose: () => void }) {
  return (
    <label className="flex min-h-11 cursor-pointer items-center gap-3 rounded-xl border border-line bg-surface p-4 has-checked:border-blue">
      <input type="radio" name="way" className="size-5 shrink-0 accent-blue" checked={checked} onChange={onChoose} />
      <span>
        <span className="block font-semibold">{title}</span>
        {note && <span className="block text-muted">{note}</span>}
      </span>
    </label>
  );
}

function TimeOver({ booking }: { booking: Booking }) {
  const { t } = useTranslation();
  const van = booking.type === "WHOLE_VEHICLE";
  return (
    <MessagePage title={t("payOver")}>
      <p className="text-muted">{t(van ? "hireOverHelp" : "payOverHelp")}</p>
      <Button asChild>
        {van ? <Link to="/my-trips">{t("mineTitle")}</Link> : <Link to={`/trips/${booking.tripId}?people=${booking.passengers.length}`}>{t("payChooseAgain")}</Link>}
      </Button>
    </MessagePage>
  );
}
