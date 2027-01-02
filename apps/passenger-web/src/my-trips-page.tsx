import { Button, Card, Pill, type PillTone } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { Waiting } from "@marketplace/web-core";
import { useTranslation } from "react-i18next";
import { Link } from "react-router";
import { type Booking, useBookings } from "./api";
import { HeldTickets } from "./change-pages";
import { HireRequests } from "./hire/hire-requests";
import { useToRate } from "./ratings";
import { RouteLine } from "./route-line";

export const states = {
  PENDING_PAYMENT: ["mineUnpaid", "wait"],
  CONFIRMED: ["mineConfirmed", "good"],
  COMPLETED: ["mineCompleted", "plain"],
  CANCELLED: ["mineCancelled", "plain"],
  EXPIRED: ["mineExpired", "plain"],
  NO_SHOW: ["mineMissed", "plain"],
} as const satisfies Record<Booking["status"], [MessageKey, PillTone]>;

function state(booking: Booking): [MessageKey, PillTone] {
  if (booking.status === "CANCELLED" && booking.replacedBy) return ["mineMoved", "plain"];
  if (booking.status === "CANCELLED" && booking.ticketHold) return ["holdHeld", "wait"];
  return booking.status === "PENDING_PAYMENT" && !isPayable(booking) ? [...states.EXPIRED] : [...states[booking.status]];
}

export function MyTripsPage() {
  const { t } = useTranslation();
  const { data, error, isFetching, refetch } = useBookings();
  if (!data) return <Waiting error={isFetching ? undefined : error} retry={refetch} />;
  const coming = data
    .filter((booking) => (booking.status === "CONFIRMED" && new Date(booking.arrivesAt) > new Date()) || isPayable(booking))
    .toSorted((a, b) => a.departsAt.localeCompare(b.departsAt));
  const past = data.filter((booking) => !coming.includes(booking));
  return (
    <div className="mx-auto flex w-full max-w-2xl flex-col gap-5">
      <h1 className="text-2xl font-bold">{t("mineTitle")}</h1>
      {data.length === 0 && (
        <Card className="flex flex-col items-start gap-4">
          <p>{t("mineNone")}</p>
          <Button asChild>
            <Link to="/">{t("goFind")}</Link>
          </Button>
        </Card>
      )}
      <HireRequests />
      <List title={t("mineComing")} bookings={coming} />
      <HeldTickets />
      <List title={t("minePast")} bookings={past} />
      <Link to="/my-car-rides" className="inline-flex min-h-11 items-center self-start font-semibold text-blue-dark underline">
        {t("rideBooked")}
      </Link>
    </div>
  );
}

const isPayable = (booking: Booking) => booking.status === "PENDING_PAYMENT" && booking.heldUntil !== undefined && new Date(booking.heldUntil) > new Date();

function List({ title, bookings }: { title: string; bookings: Booking[] }) {
  const { t } = useTranslation();
  const toRate = useToRate().data ?? [];
  if (bookings.length === 0) return null;
  return (
    <section className="flex flex-col gap-3">
      <h2 className="text-xl font-bold">{title}</h2>
      <ul className="flex flex-col gap-3">
        {bookings.map((booking) => {
          const [text, tone] = state(booking);
          return (
            <li key={booking.id}>
              <Card className="flex flex-col items-start gap-3 p-5">
                <div className="flex w-full flex-wrap items-center justify-between gap-2">
                  <span className="font-semibold">{booking.reference}</span>
                  <Pill tone={tone}>{t(text)}</Pill>
                </div>
                <RouteLine on={booking.pickup} off={booking.dropoff} />
                <p className="text-muted">
                  {booking.type === "WHOLE_VEHICLE" ? t("hireVan") : t("seatMany", { labels: booking.passengers.map((person) => person.seat).join(", ") })} · {booking.company}
                </p>
                {isPayable(booking) && (
                  <Button asChild>
                    <Link to={`/bookings/${booking.id}/pay`}>{t("minePay")}</Link>
                  </Button>
                )}
                {booking.move?.answer === "WAITING" && (
                  <Button asChild>
                    <Link to={`/bookings/${booking.id}/move`}>{t("movedLook")}</Link>
                  </Button>
                )}
                {toRate.includes(booking.id) && (
                  <Button asChild>
                    <Link to={`/bookings/${booking.id}/rate`}>{t("vanRateThis")}</Link>
                  </Button>
                )}
                {booking.status === "CANCELLED" && (
                  <Button asChild variant="outline">
                    <Link to={`/bookings/${booking.id}`}>{t("mineDetails")}</Link>
                  </Button>
                )}
                {(booking.status === "CONFIRMED" || booking.status === "COMPLETED") && (
                  <Button asChild variant="outline">
                    <Link to={`/bookings/${booking.id}`}>{t("ticketShow")}</Link>
                  </Button>
                )}
              </Card>
            </li>
          );
        })}
      </ul>
    </section>
  );
}
