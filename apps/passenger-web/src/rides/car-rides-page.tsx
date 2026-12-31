import { Button, Card, Pill } from "@marketplace/design-system";
import { Waiting } from "@marketplace/web-core";
import { useTranslation } from "react-i18next";
import { Link } from "react-router";
import { states } from "../my-trips-page";
import { RouteLine } from "../route-line";
import type { CarBooking } from "./rides";
import { useCarBookings, useSeatsText } from "./use-rides";

const payable = (booking: CarBooking) => booking.status === "PENDING_PAYMENT" && booking.heldUntil !== undefined && new Date(booking.heldUntil) > new Date();

/** Seats that this person has booked in shared cars. */
export function CarRidesPage() {
  const { t } = useTranslation();
  const { data, error, isFetching, refetch } = useCarBookings();
  if (!data) return <Waiting error={isFetching ? undefined : error} retry={refetch} />;
  const coming = data
    .filter((booking) => (booking.status === "CONFIRMED" && new Date(booking.arrivesAt) > new Date()) || payable(booking))
    .toSorted((a, b) => a.departsAt.localeCompare(b.departsAt));
  const past = data.filter((booking) => !coming.includes(booking));
  return (
    <div className="mx-auto flex w-full max-w-2xl flex-col gap-5">
      <h1 className="text-2xl font-bold">{t("rideBooked")}</h1>
      {data.length === 0 && (
        <Card className="flex flex-col items-start gap-4">
          <p>{t("rideBookedNone")}</p>
          <Button asChild>
            <Link to="/">{t("rideFind")}</Link>
          </Button>
        </Card>
      )}
      <List title={t("mineComing")} bookings={coming} />
      <List title={t("minePast")} bookings={past} />
      <Link to="/car-offers" className="inline-flex min-h-11 items-center self-start font-semibold text-blue-dark underline">
        {t("offerMine")}
      </Link>
      <Link to="/my-trips" className="inline-flex min-h-11 items-center self-start font-semibold text-blue-dark underline">
        {t("rideVanTrips")}
      </Link>
    </div>
  );
}

function List({ title, bookings }: { title: string; bookings: CarBooking[] }) {
  const { t } = useTranslation();
  const seatsText = useSeatsText();
  if (bookings.length === 0) return null;
  return (
    <section className="flex flex-col gap-3">
      <h2 className="text-xl font-bold">{title}</h2>
      <ul className="flex flex-col gap-3">
        {bookings.map((booking) => {
          const [text, tone] = booking.status === "PENDING_PAYMENT" && !payable(booking) ? states.EXPIRED : states[booking.status];
          return (
            <li key={booking.id}>
              <Card className="flex flex-col items-start gap-3 p-5">
                <div className="flex w-full flex-wrap items-center justify-between gap-2">
                  <span className="font-semibold">{booking.reference}</span>
                  <Pill tone={tone}>{t(text)}</Pill>
                </div>
                <RouteLine on={booking.pickup} off={booking.dropoff} />
                <p className="text-muted">
                  {seatsText(booking.passengers.map((person) => person.seat))} · {booking.car}
                </p>
                {payable(booking) && (
                  <Button asChild>
                    <Link to={`/car-bookings/${booking.id}/pay`}>{t("minePay")}</Link>
                  </Button>
                )}
                {booking.rateUntil && (
                  <Button asChild>
                    <Link to={`/car-bookings/${booking.id}/rate`}>{t("rateRide")}</Link>
                  </Button>
                )}
                {(booking.status === "CONFIRMED" || booking.status === "COMPLETED") && (
                  <Button asChild variant="outline">
                    <Link to={`/car-bookings/${booking.id}`}>{t("rideTicketShow")}</Link>
                  </Button>
                )}
                {booking.status === "CANCELLED" && (
                  <Link to={`/car-bookings/${booking.id}`} className="inline-flex min-h-11 items-center font-semibold text-blue-dark underline">
                    {t("rideRefundShow")}
                  </Link>
                )}
              </Card>
            </li>
          );
        })}
      </ul>
    </section>
  );
}
