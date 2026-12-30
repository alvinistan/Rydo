import { Button, Card, Facts } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { api, Failure, useDates, useMoney, Waiting } from "@marketplace/web-core";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { type ReactNode, useState } from "react";
import { useTranslation } from "react-i18next";
import { Link, Navigate, useNavigate, useParams } from "react-router";
import { type Booking, type BookingMove, useBooking } from "./api";
import { RouteLine } from "./route-line";

const errors = {
  ANSWER_NOT_POSSIBLE: "errorMoveAnswered",
  TRIP_NOT_POSSIBLE: "errorMoveGone",
  NOT_ENOUGH_SEATS: "errorMoveGone",
} as const satisfies Record<string, MessageKey>;

type Step = { booking: Booking; move: BookingMove };

/** Loads the booking. Without a move that waits for an answer there is nothing to do here. */
function WithMove({ children }: { children: (step: Step) => ReactNode }) {
  const { id = "" } = useParams();
  const { data: booking, error, isFetching, refetch } = useBooking(id);
  if (!booking) return <Waiting error={isFetching ? undefined : error} retry={refetch} />;
  if (booking.move?.answer !== "WAITING") return <Navigate to={`/bookings/${id}`} replace />;
  return <div className="mx-auto flex w-full max-w-2xl flex-col gap-5">{children({ booking, move: booking.move })}</div>;
}

/** Sends an answer, and then shows the booking as it is now. */
function useAnswer<Input = void>(id: string, send: (input: Input) => Promise<unknown>) {
  const queries = useQueryClient();
  const navigate = useNavigate();
  return useMutation({
    mutationFn: send,
    onSuccess: () => navigate(`/bookings/${id}`),
    onSettled: () => Promise.all([["booking", id], ["bookings"], ["tickets", id], ["other-trips", id]].map((queryKey) => queries.invalidateQueries({ queryKey }))),
  });
}

export const MovedPage = () => <WithMove>{(step) => <Moved {...step} />}</WithMove>;
export const OtherTripPage = () => <WithMove>{(step) => <OtherTrips {...step} />}</WithMove>;
export const RefusePage = () => <WithMove>{(step) => <Refuse {...step} />}</WithMove>;

function Moved({ booking, move }: Step) {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const money = useMoney();
  const accept = useAnswer(booking.id, () => api.POST("/api/v1/bookings/{id}/move/accept", { params: { path: { id: booking.id } } }));
  const seats = booking.passengers.map((person) => person.seat).join(", ");
  return (
    <>
      <p className="font-semibold text-muted">{t("movedTitle")}</p>
      <div className="flex flex-col gap-2">
        <h1 className="text-2xl font-bold">{t("movedTo", { company: booking.company })}</h1>
        <p className="text-muted">
          {t("movedWhy", { company: move.fromCompany })} {move.mayRefuse && t("movedCanSay")}
        </p>
      </div>
      <Card className="flex flex-col gap-4">
        <RouteLine on={booking.pickup} off={booking.dropoff} />
        <p className="font-semibold">{booking.vehicle}</p>
        {booking.registrationNumber && booking.driver && <p>{t("bookedVan", { plate: booking.registrationNumber, driver: booking.driver })}</p>}
      </Card>
      <Card className="flex flex-col gap-4">
        <h2 className="text-xl font-bold">{t("movedChanges")}</h2>
        <Facts
          rows={[
            [t("movedCompany"), `${move.fromCompany} → ${booking.company}`],
            [t("movedLeaves"), `${dayTime(move.fromDepartsAt)} → ${dayTime(booking.departsAt)}`],
            [t("movedSeats"), `${move.fromSeats.join(", ")} → ${seats}`],
            [t("movedPaid"), money(booking.fare)],
            [t("movedMore"), money(0)],
          ]}
        />
        <p className="text-sm text-muted">{t("movedProtected", { company: booking.company })}</p>
      </Card>
      <p className="rounded-xl bg-orange/10 p-4 text-orange-text">
        {t("movedAnswerBy", { time: dayTime(move.answerBy) })} {t(move.withoutAnswer === "ACCEPT" ? "movedSilent" : "movedSilentRefund", { company: booking.company })}
      </p>
      <Failure error={accept.error} own={errors} />
      <div className="flex flex-wrap gap-3">
        <Button disabled={accept.isPending} onClick={() => accept.mutate()}>
          {t("movedOk")}
        </Button>
        {move.mayChooseOther && (
          <Button variant="outline" asChild>
            <Link to={`/bookings/${booking.id}/move/other`}>{t("movedOther")}</Link>
          </Button>
        )}
        {move.mayRefuse && (
          <Button variant="outline" asChild>
            <Link to={`/bookings/${booking.id}/move/refuse`}>{t("movedNo")}</Link>
          </Button>
        )}
      </div>
    </>
  );
}

function OtherTrips({ booking, move }: Step) {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const money = useMoney();
  const [chosen, setChosen] = useState<string>();
  const path = { params: { path: { id: booking.id } } };
  const { data, error, isFetching, refetch } = useQuery({
    queryKey: ["other-trips", booking.id],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/bookings/{id}/move/trips", { ...path, signal })).data ?? [],
    // Others book at the same time.
    refetchInterval: 15_000,
    retry: false,
    enabled: move.mayChooseOther,
  });
  const take = useAnswer(booking.id, (tripId: string) => api.POST("/api/v1/bookings/{id}/move/other-trip", { ...path, body: { tripId } }));
  if (!move.mayChooseOther) return <Navigate to={`/bookings/${booking.id}/move`} replace />;
  const trip = data?.find((one) => one.tripId === chosen) ?? data?.[0];
  return (
    <>
      <h1 className="text-2xl font-bold">{t("movedOther")}</h1>
      <p className="text-muted">{t("movedOtherHelp")}</p>
      {!data && <Waiting part error={isFetching ? undefined : error} retry={refetch} />}
      {data?.length === 0 && <p className="rounded-xl bg-orange/10 p-4 text-orange-text">{t("movedNone")}</p>}
      <fieldset className="flex flex-col gap-3">
        <legend className="sr-only">{t("movedOther")}</legend>
        {data?.map((one) => (
          <label key={one.tripId} className="flex min-h-11 cursor-pointer items-center gap-3 rounded-xl border border-line bg-surface p-4 has-checked:border-blue">
            <input type="radio" name="trip" className="size-5 shrink-0 accent-blue" checked={one === trip} onChange={() => setChosen(one.tripId)} />
            <span>
              <span className="block font-semibold">{`${dayTime(one.departsAt)} – ${dayTime(one.arrivesAt)}`}</span>
              <span className="block">{`${one.company}, ${one.vehicle}`}</span>
              <span className="block text-muted">{t("movedFree", { count: one.freeSeats })}</span>
            </span>
          </label>
        ))}
      </fieldset>
      <Card>
        <Facts
          rows={[
            [t("movedPaid"), money(booking.fare)],
            [t("movedMore"), money(0)],
          ]}
        />
      </Card>
      <Failure error={take.error} own={errors} />
      <div className="flex flex-wrap gap-3">
        {trip && (
          <Button disabled={take.isPending} onClick={() => take.mutate(trip.tripId)}>
            {t("movedTake")}
          </Button>
        )}
        {move.mayRefuse && (
          <Button variant="outline" asChild>
            <Link to={`/bookings/${booking.id}/move/refuse`}>{t("movedNoTrip")}</Link>
          </Button>
        )}
        <Button variant="outline" asChild>
          <Link to={`/bookings/${booking.id}/move`}>{t("movedGoBack")}</Link>
        </Button>
      </div>
    </>
  );
}

function Refuse({ booking, move }: Step) {
  const { t } = useTranslation();
  const money = useMoney();
  const refuse = useAnswer(booking.id, () => api.POST("/api/v1/bookings/{id}/move/refuse", { params: { path: { id: booking.id } } }));
  if (!move.mayRefuse) return <Navigate to={`/bookings/${booking.id}/move`} replace />;
  const fee = booking.fare - move.refund;
  return (
    <>
      <h1 className="text-2xl font-bold">{t("movedSure")}</h1>
      <Card className="flex flex-col gap-4">
        <Facts
          rows={[
            [t("movedPaid"), money(booking.fare)],
            [t("movedFee"), money(fee)],
            [t("movedBack"), money(move.refund)],
          ]}
        />
        {fee === 0 && <p className="text-sm text-muted">{t("movedNoFee")}</p>}
      </Card>
      <p className="text-muted">{t("movedSeatGone")}</p>
      <Failure error={refuse.error} own={errors} />
      <div className="flex flex-wrap gap-3">
        <Button className="bg-danger hover:bg-danger/90" disabled={refuse.isPending} onClick={() => refuse.mutate()}>
          {t("movedRefund", { amount: money(move.refund) })}
        </Button>
        <Button variant="outline" asChild>
          <Link to={`/bookings/${booking.id}/move`}>{t("movedGoBack")}</Link>
        </Button>
      </div>
    </>
  );
}

/** A booking that ended because the passenger refused the other van. */
export function RefusedCard({ booking, move }: Step) {
  const { t } = useTranslation();
  const money = useMoney();
  return (
    <div className="mx-auto flex w-full max-w-2xl flex-col gap-5">
      <h1 className="text-2xl font-bold">{t("movedRefused")}</h1>
      <p className="font-semibold text-muted">{t("bookedReference", { reference: booking.reference })}</p>
      <Card className="flex flex-col gap-4">
        <Facts
          rows={[
            [t("movedPaid"), money(booking.fare)],
            [t("movedBack"), money(move.refund)],
          ]}
        />
        <p className="text-muted">{t("movedRefusedHelp")}</p>
      </Card>
      <Button variant="outline" asChild>
        <Link to="/my-trips">{t("mineTitle")}</Link>
      </Button>
    </div>
  );
}
