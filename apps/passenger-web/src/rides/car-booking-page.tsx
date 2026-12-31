import { Button, Card, Facts, Pill } from "@marketplace/design-system";
import { useMoney, Waiting } from "@marketplace/web-core";
import { QRCodeSVG } from "qrcode.react";
import { useTranslation } from "react-i18next";
import { Link, Navigate, useParams } from "react-router";
import { Refunds } from "../refunds";
import { RouteLine } from "../route-line";
import { BookedCarPhoto, OwnerFace } from "./photos";
import type { CarBooking } from "./rides";
import { useCarBooking, useSeatsText } from "./use-rides";

/** A paid booking with its one ticket. */
export function CarBookingPage() {
  const { t } = useTranslation();
  const seatsText = useSeatsText();
  const money = useMoney();
  const { id = "" } = useParams();
  const { data: booking, error, isFetching, refetch } = useCarBooking(id);
  if (!booking) return <Waiting error={isFetching ? undefined : error} retry={refetch} />;
  if (booking.status === "PENDING_PAYMENT" || booking.status === "EXPIRED") return <Navigate to={`/car-bookings/${id}/pay`} replace />;
  if (booking.status === "CANCELLED") return <Cancelled booking={booking} />;
  const { ticket } = booking;
  return (
    <div className="mx-auto flex w-full max-w-2xl flex-col gap-5">
      <div className="rounded-2xl bg-green-text p-6 text-white">
        <h1 className="text-3xl font-bold">{t("bookedTitle")}</h1>
        <p>{t("bookedReference", { reference: booking.reference })}</p>
      </div>
      <Card className="flex flex-col gap-4">
        <RouteLine on={booking.pickup} off={booking.dropoff} />
        {booking.ownerPhone && <BookedCarPhoto booking={id} car={booking.car} />}
        <p className="font-semibold">{booking.car}</p>
        <div className="flex items-center gap-4">
          {booking.ownerPhone && <OwnerFace name={booking.owner} booking={id} />}
          {booking.registrationNumber && <p>{t("rideBookedCar", { plate: booking.registrationNumber, owner: booking.owner })}</p>}
        </div>
        {booking.ownerPhone && (
          <a href={`tel:${booking.ownerPhone}`} className="inline-flex min-h-11 items-center self-start font-semibold text-blue-dark underline">
            {t("rideCallOwner", { phone: booking.ownerPhone })}
          </a>
        )}
        <Facts
          rows={[
            [t("payTotal"), money(booking.total)],
            [t("ridePeople"), booking.passengers.map((person) => `${person.fullName} (${person.seat})`).join(", ")],
          ]}
        />
        <p className="text-sm text-muted">{t("rideCancelTerms", { hours: booking.freeCancellationHours, percent: booking.lateRefundPercent })}</p>
      </Card>
      {ticket && (
        <section className="flex flex-col gap-4">
          <h2 className="text-2xl font-bold">{t("rideTicket")}</h2>
          <Card className="flex flex-col items-center gap-3">
            <QRCodeSVG value={ticket.qr} size={200} marginSize={2} title={booking.reference} />
            <span className="text-lg font-bold">{booking.reference}</span>
            <span>{seatsText(booking.passengers.map((person) => person.seat))}</span>
            <Pill tone={ticket.status === "ISSUED" ? "good" : "plain"}>{t(ticket.status === "ISSUED" ? "ticketReady" : ticket.status === "CANCELLED" ? "mineCancelled" : "ticketUsed")}</Pill>
          </Card>
          <p className="text-muted">{t("rideTicketHelp")}</p>
        </section>
      )}
      {booking.status === "CONFIRMED" && (
        <Button asChild>
          <Link to={`/car-bookings/${id}/track`}>{t("rideTrackShow")}</Link>
        </Button>
      )}
      {booking.status === "CONFIRMED" && (
        <Button variant="outline" asChild>
          <Link to={`/car-bookings/${id}/messages`}>{t("msgOwner")}</Link>
        </Button>
      )}
      {booking.status === "COMPLETED" && (
        <Button variant={booking.rateUntil ? "primary" : "outline"} asChild>
          <Link to={`/car-bookings/${id}/rate`}>{t(booking.rateUntil ? "rateRide" : "rateReviews")}</Link>
        </Button>
      )}
      <Button variant="outline" asChild>
        <Link to={`/car-bookings/${id}/safety`}>{t("safeTitle")}</Link>
      </Button>
      <Refunds booking={id} car />
      {booking.cancellation && (
        <Link to={`/car-bookings/${id}/cancel`} className="inline-flex min-h-11 items-center self-center font-semibold text-danger underline">
          {t("cancelLink")}
        </Link>
      )}
      <Button variant="outline" asChild>
        <Link to="/my-car-rides">{t("rideBooked")}</Link>
      </Button>
    </div>
  );
}

/** A booking that has ended, with the way of the money. */
function Cancelled({ booking }: { booking: CarBooking }) {
  const { t } = useTranslation();
  return (
    <div className="mx-auto flex w-full max-w-2xl flex-col gap-5">
      <h1 className="text-2xl font-bold">{t("mineCancelled")}</h1>
      <p className="font-semibold text-muted">{t("bookedReference", { reference: booking.reference })}</p>
      <Card>
        <RouteLine on={booking.pickup} off={booking.dropoff} />
      </Card>
      <Refunds booking={booking.id} car none={<p className="text-muted">{t("refundNone")}</p>} />
      <Button variant="outline" asChild>
        <Link to="/my-car-rides">{t("rideBooked")}</Link>
      </Button>
    </div>
  );
}
