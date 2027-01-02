import { Button, Card, Facts, Pill } from "@marketplace/design-system";
import { api, useDates, useMoney, Waiting } from "@marketplace/web-core";
import { useQuery } from "@tanstack/react-query";
import { QRCodeSVG } from "qrcode.react";
import { useTranslation } from "react-i18next";
import { Link, Navigate, useParams } from "react-router";
import { type Booking, useBooking } from "./api";
import { Extras } from "./hire/extras";
import { CancelledBooking, Refunds, RefundSteps } from "./refunds";
import { RouteLine } from "./route-line";

/** A paid booking with its tickets. */
export function BookingPage() {
  const { t } = useTranslation();
  const money = useMoney();
  const { id = "" } = useParams();
  const { data: booking, error, isFetching, refetch } = useBooking(id);
  if (!booking) return <Waiting error={isFetching ? undefined : error} retry={refetch} />;
  if (booking.status === "PENDING_PAYMENT" || booking.status === "EXPIRED") return <Navigate to={`/bookings/${id}/pay`} replace />;
  if (booking.status === "CANCELLED") return <CancelledBooking booking={booking} />;
  return (
    <div className="mx-auto flex w-full max-w-2xl flex-col gap-5">
      <div className="rounded-2xl bg-green-text p-6 text-white">
        <h1 className="text-3xl font-bold">{t(booking.type === "WHOLE_VEHICLE" ? "hireBooked" : booking.move?.answer === "OTHER_TRIP" ? "movedNewTrip" : booking.replaces ? "changeDone" : "bookedTitle")}</h1>
        <p>{t("bookedReference", { reference: booking.reference })}</p>
      </div>
      {booking.move?.answer === "WAITING" && (
        <Card className="flex flex-col items-start gap-3">
          <h2 className="text-xl font-bold">{t("movedTitle")}</h2>
          <p>{t("movedTo", { company: booking.company })}</p>
          <Button asChild>
            <Link to={`/bookings/${id}/move`}>{t("movedLook")}</Link>
          </Button>
        </Card>
      )}
      {booking.status === "CONFIRMED" && (
        <Button asChild>
          <Link to={`/bookings/${id}/track`}>{t("trackShow")}</Link>
        </Button>
      )}
      <Card className="flex flex-col gap-4">
        <RouteLine on={booking.pickup} off={booking.dropoff} />
        <p className="font-semibold">
          {booking.vehicle}, {booking.company}
        </p>
        {booking.registrationNumber && booking.driver && <p>{t("bookedVan", { plate: booking.registrationNumber, driver: booking.driver })}</p>}
        <Facts
          rows={[
            [t("hireVan"), booking.type === "WHOLE_VEHICLE" ? t("hirePeople", { count: booking.passengerCount }) : undefined],
            [t("payTotal"), money(booking.fare)],
          ]}
        />
        {booking.paymentMethod !== "CASH" && <RefundSteps steps={booking.refundSteps} />}
      </Card>
      {booking.paymentMethod === "CASH" && <CashToDriver booking={id} />}
      {booking.type === "WHOLE_VEHICLE" && <Extras booking={id} />}
      <Refunds booking={id} />
      <Tickets id={id} names={new Map(booking.passengers.map((person) => [person.seatNo, person]))} />
      <Button variant="outline" asChild>
        <Link to={`/help?booking=${id}`}>{t("helpGet")}</Link>
      </Button>
      <Button variant="outline" asChild>
        <Link to="/my-trips">{t("mineTitle")}</Link>
      </Button>
      {booking.cancellation && (
        <Link to={`/bookings/${id}/${booking.options ? "change" : "cancel"}`} className="inline-flex min-h-11 items-center self-center font-semibold text-danger underline">
          {t(booking.options ? "changeLink" : "cancelLink")}
        </Link>
      )}
    </div>
  );
}

/** What the passenger still pays in the van, and a receipt for each time the driver took money. */
function CashToDriver({ booking }: { booking: string }) {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const money = useMoney();
  const { data, error, isFetching, refetch } = useQuery({
    queryKey: ["booking", booking, "cash"],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/bookings/{id}/cash", { params: { path: { id: booking } }, signal })).data,
    refetchInterval: 30_000,
  });
  if (!data) return <Waiting part error={isFetching ? undefined : error} retry={refetch} />;
  return (
    <Card className="flex flex-col gap-4">
      <h2 className="text-xl font-bold">{data.outstanding > 0 ? t("cashBring", { amount: money(data.outstanding) }) : t("cashPaid")}</h2>
      <Facts
        rows={[
          [t("cashFare"), money(data.due)],
          [t("cashPaid"), money(data.collected)],
          [t("cashLeft"), money(data.outstanding)],
        ]}
      />
      <ul className="flex flex-col gap-1 empty:hidden">
        {data.receipts.map((receipt) => (
          <li key={receipt.reference} className="text-sm text-muted">
            {`${t("cashReceipt", { reference: receipt.reference })}: ${money(receipt.amount)}, ${dayTime(receipt.at)}`}
          </li>
        ))}
      </ul>
    </Card>
  );
}

function Tickets({ id, names }: { id: string; names: Map<number | undefined, Booking["passengers"][number]> }) {
  const { t } = useTranslation();
  const { data, error, isFetching, refetch } = useQuery({
    queryKey: ["tickets", id],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/bookings/{id}/tickets", { params: { path: { id } }, signal })).data ?? [],
  });
  return (
    <section className="flex flex-col gap-4">
      <h2 className="text-2xl font-bold">{t("ticketYours")}</h2>
      {data ? (
        <ul className="grid gap-4 sm:grid-cols-2">
          {data.map((ticket) => (
            <li key={ticket.reference}>
              <Card className="flex flex-col items-center gap-3">
                <QRCodeSVG value={ticket.qr} size={200} marginSize={2} title={ticket.reference} />
                <span className="text-lg font-bold">{ticket.reference}</span>
                <Pill tone={ticket.status === "ISSUED" ? "good" : "plain"}>{t(ticket.status === "ISSUED" ? "ticketReady" : ticket.status === "CANCELLED" ? "mineCancelled" : "ticketUsed")}</Pill>
                <div className="w-full">
                  <Facts
                    rows={[
                      [t("ticketPassenger"), names.get(ticket.seatNo)?.fullName],
                      [t("ticketSeat"), names.get(ticket.seatNo)?.seat ?? t("hireVan")],
                    ]}
                  />
                </div>
              </Card>
            </li>
          ))}
        </ul>
      ) : (
        <Waiting part error={isFetching ? undefined : error} retry={refetch} />
      )}
      <p className="text-muted">{t("ticketHelp")}</p>
    </section>
  );
}
