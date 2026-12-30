import { Button, Card, Facts, MessagePage } from "@marketplace/design-system";
import { api, Failure, useMoney, Waiting } from "@marketplace/web-core";
import { useMutation, useQueryClient } from "@tanstack/react-query";
import { useTranslation } from "react-i18next";
import { Link, Navigate, useNavigate, useParams } from "react-router";
import { useSecondsLeft } from "../pay-page";
import { TestPayment, usePayment } from "../payment";
import { RouteLine } from "../route-line";
import { type CarBooking, carBookingErrors } from "./rides";
import { useCarBooking } from "./use-rides";

export function CarPayPage() {
  const { id = "" } = useParams();
  const { data, error, isFetching, refetch } = useCarBooking(id);
  if (!data) return <Waiting error={isFetching ? undefined : error} retry={refetch} />;
  if (data.status === "PENDING_PAYMENT" && data.heldUntil) return <Pay booking={data} heldUntil={data.heldUntil} />;
  if (data.status === "EXPIRED") return <TimeOver booking={data} />;
  return <Navigate to={data.status === "CANCELLED" ? "/my-car-rides" : `/car-bookings/${id}`} replace />;
}

function Pay({ booking, heldUntil }: { booking: CarBooking; heldUntil: string }) {
  const { t } = useTranslation();
  const money = useMoney();
  const go = useNavigate();
  const queries = useQueryClient();
  const seconds = useSecondsLeft(heldUntil);
  const fresh = () => queries.invalidateQueries({ queryKey: ["car-bookings"] });
  const { start, finish } = usePayment({ bookingId: booking.id, service: "CAR_SHARING" }, fresh);
  const giveUp = useMutation({
    mutationFn: () => api.POST("/api/v1/car-sharing/bookings/{id}/cancel", { params: { path: { id: booking.id } } }),
    onSuccess: async () => {
      await go("/my-car-rides", { replace: true });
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
      <Card className="flex flex-col gap-3">
        <p className="font-semibold">
          {booking.car}, {booking.owner}
        </p>
        <RouteLine on={booking.pickup} off={booking.dropoff} />
      </Card>
      <Card className="flex flex-col gap-3">
        <Facts
          rows={[
            [t("payYourSeats"), booking.passengers.map((person) => person.seat).join(", ")],
            [t("payLine", { count: booking.passengers.length, price: money(booking.seatPrice) }), money(booking.fare)],
            [t("rideFee"), booking.fee > 0 ? money(booking.fee) : undefined],
            [t("payTotal"), money(booking.total)],
          ]}
        />
        <p className="text-sm text-muted">{t("ridePriceFixed")}</p>
        <p className="text-sm text-muted">{t("rideCancelTerms", { hours: booking.freeCancellationHours, percent: booking.lateRefundPercent })}</p>
      </Card>
      {payment?.test ? (
        <TestPayment id={payment.id} finish={finish} />
      ) : (
        <>
          <div aria-live="polite">{finish.data?.status === "FAILED" && <p className="font-medium text-danger">{t("payFailed")}</p>}</div>
          <Button disabled={start.isPending} onClick={() => start.mutate()}>
            {t("payButton", { amount: money(booking.total) })}
          </Button>
        </>
      )}
      {finish.data?.status === "REFUND_PENDING" && (
        <p role="alert" className="font-medium text-danger">
          {t("payTooLate")}
        </p>
      )}
      <Failure error={start.error ?? finish.error ?? giveUp.error} own={carBookingErrors} />
      <Button variant="outline" disabled={giveUp.isPending || finish.isPending} onClick={() => giveUp.mutate()}>
        {t("payGiveUp")}
      </Button>
    </div>
  );
}

function TimeOver({ booking }: { booking: CarBooking }) {
  const { t } = useTranslation();
  return (
    <MessagePage title={t("payOver")}>
      <p className="text-muted">{t("payOverHelp")}</p>
      <Button asChild>
        <Link to={`/cars/${booking.tripId}?people=${booking.passengers.length}&on=${booking.pickup.id}&off=${booking.dropoff.id}`}>{t("payChooseAgain")}</Link>
      </Button>
    </MessagePage>
  );
}
