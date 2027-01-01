import type { components } from "@marketplace/api-client";
import { Button, Panel, Pill, type PillTone } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { api, MoveTable, useCompany, useDates, useMoney, usePlaceName, Waiting } from "@marketplace/web-core";
import { useInfiniteQuery } from "@tanstack/react-query";
import { useTranslation } from "react-i18next";
import { Link } from "react-router";
import { NoCompany } from "./no-company";

type Page = components["schemas"]["CompanyBookingPage"];

const states = {
  CONFIRMED: ["mineConfirmed", "good"],
  COMPLETED: ["mineCompleted", "plain"],
  CANCELLED: ["mineCancelled", "plain"],
  NO_SHOW: ["boardMissed", "wait"],
  MOVED_AWAY: ["bookingsAway", "wait"],
} as const satisfies Record<Page["bookings"][number]["state"], [MessageKey, PillTone]>;

export function BookingsPage() {
  const company = useCompany();
  if (company.data === undefined) return <Waiting error={company.error} retry={company.refetch} />;
  return company.data ? <Bookings /> : <NoCompany />;
}

function Bookings() {
  const { t } = useTranslation();
  const { name } = usePlaceName();
  const { dayTime } = useDates();
  const money = useMoney();
  const list = useInfiniteQuery({
    queryKey: ["bookings"],
    queryFn: async ({ pageParam, signal }) => {
      const { data } = await api.GET("/api/v1/owner/bookings", { params: { query: pageParam ? { before: pageParam } : {} }, signal });
      return data ?? { bookings: [] };
    },
    initialPageParam: 0,
    getNextPageParam: (page: Page) => page.next,
  });
  if (!list.data) return <Waiting error={list.error} retry={list.refetch} />;
  const bookings = list.data.pages.flatMap((page) => page.bookings);
  return (
    <div className="flex max-w-6xl flex-col gap-5">
      <h1 className="text-2xl font-bold">{t("bookingsTitle")}</h1>
      <Panel title={t("bookingsEvery")}>
        {bookings.length === 0 ? (
          <p>{t("bookingsNone")}</p>
        ) : (
          <MoveTable
            head={["moveBooking", "bookingsWho", "earnTrip", "cashFare", "earnCommission", "earnYouGet", "earnState"]}
            rows={bookings.map((one, index) => {
              const [state, tone] = states[one.state];
              return {
                key: String(index),
                cells: [
                  one.reference ?? "–",
                  one.fullVan ? t("bookingsVan", { name: one.passenger ?? t("ticketPassenger") }) : t("bookingsSeats", { name: one.passenger ?? t("ticketPassenger"), count: one.people }),
                  <Link key="trip" to={`/trips/${one.tripId}`} className="inline-flex min-h-11 flex-col justify-center text-blue-dark underline">
                    <span className="font-semibold">{`${name(one.from)} – ${name(one.to)}`}</span>
                    <span>{dayTime(one.departsAt)}</span>
                  </Link>,
                  one.cash ? `${money(one.fare)} · ${t("bookingsCash")}` : money(one.fare),
                  money(one.commission),
                  money(one.earns),
                  <Pill key="state" tone={tone}>
                    {t(state)}
                  </Pill>,
                ],
              };
            })}
          />
        )}
        {list.hasNextPage && (
          <Button variant="outline" className="self-start" disabled={list.isFetchingNextPage} onClick={() => void list.fetchNextPage()}>
            {t("bookingsMore")}
          </Button>
        )}
      </Panel>
      <p className="text-muted">{t("bookingsHelp")}</p>
    </div>
  );
}
