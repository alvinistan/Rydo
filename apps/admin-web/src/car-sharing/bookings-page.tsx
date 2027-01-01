import type { components } from "@marketplace/api-client";
import { Card, Pill, type PillTone } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { api, useDates, useMoney, usePlaceName, Waiting } from "@marketplace/web-core";
import { keepPreviousData, useQuery } from "@tanstack/react-query";
import { useTranslation } from "react-i18next";
import { Link } from "react-router";
import { bookingPath } from "../booking-path";
import { linkStyle, Rows, Search, useSearch } from "./desk";

type Booking = components["schemas"]["AdminCarBooking"];

const errors = { FORBIDDEN: "errorAdminOnly" } as const;

const states = {
  PENDING_PAYMENT: ["deskPaying", "wait"],
  CONFIRMED: ["mineConfirmed", "good"],
  COMPLETED: ["tripFinished", "plain"],
  NO_SHOW: ["boardMissed", "bad"],
  CANCELLED: ["mineCancelled", "bad"],
  EXPIRED: ["mineExpired", "plain"],
} as const satisfies Record<Booking["status"], [MessageKey, PillTone]>;

export function BookingPill({ status }: { status: Booking["status"] }) {
  const { t } = useTranslation();
  const [text, tone] = states[status];
  return <Pill tone={tone}>{t(text)}</Pill>;
}

export function BookingsPage() {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const { name } = usePlaceName();
  const money = useMoney();
  const search = useSearch();
  const { data, error, refetch } = useQuery({
    queryKey: ["car-bookings", search.query],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/admin/car-sharing/bookings", { params: { query: search.query }, signal })).data ?? [],
    placeholderData: keepPreviousData,
    retry: false,
  });
  return (
    <div className="flex max-w-5xl flex-col gap-5">
      <h1 className="text-2xl font-bold">{t("deskBookings")}</h1>
      <Search search={search} label="deskBookingsFind" />
      {!data ? (
        <Waiting part error={error} retry={refetch} own={errors} />
      ) : (
        <Rows rows={data}>
          {(one) => (
            <Card className="flex flex-col gap-1 p-5">
              <div className="flex flex-wrap items-center justify-between gap-x-4 gap-y-1">
                <Link to={bookingPath(one.reference)} className={linkStyle}>
                  {one.reference}
                </Link>
                <BookingPill status={one.status} />
              </div>
              <h2 className="font-bold">{t("findTitle", { from: name(one.from), to: name(one.to) })}</h2>
              <p>{[dayTime(one.departsAt), t("deskSeats", { count: one.seats }), money(one.total)].join(" · ")}</p>
              <People passenger={one.passenger} owner={one.owner} />
            </Card>
          )}
        </Rows>
      )}
    </div>
  );
}

function People({ passenger, owner }: { passenger: string; owner: string }) {
  const { t } = useTranslation();
  return (
    <p className="text-muted">
      {passenger && `${t("bookingsWho")}: ${passenger} · `}
      {`${t("shareCarOwner")}: ${owner}`}
    </p>
  );
}
