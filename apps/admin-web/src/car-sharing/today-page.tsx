import { Button, Card, Panel } from "@marketplace/design-system";
import { api, useDates, useMoney, usePlaceName, Waiting } from "@marketplace/web-core";
import { useQuery } from "@tanstack/react-query";
import { useTranslation } from "react-i18next";
import { Link } from "react-router";
import { useDashboard } from "../checks/api";
import { useCases } from "../help/api";
import { CaseLink } from "../help/pages";
import { linkStyle } from "./desk";
import { State } from "./trips-page";

const own = { FORBIDDEN: "errorAdminOnly" } as const;
const REFRESH = 30_000;

/** What waits for the team in Car Sharing alone. The dashboard of the admin counts all services. */
export function TodayPage() {
  const { t } = useTranslation();
  const { dayOf } = useDates();
  const money = useMoney();
  const checks = useDashboard();
  const cases = useCases(["OPEN", "ANSWERED"]);
  const refunds = useQuery({ queryKey: ["refunds"], queryFn: async ({ signal }) => (await api.GET("/api/v1/admin/refunds", { signal })).data ?? [], refetchInterval: REFRESH, retry: false });
  if (!checks.data || !cases.data || !refunds.data) {
    const failed = [checks, cases, refunds].find((one) => one.error);
    return <Waiting error={failed?.error ?? null} retry={() => failed?.refetch()} own={own} />;
  }
  const shared = cases.data.filter((one) => one.carSharing);
  const urgent = shared.filter((one) => one.topic === "EMERGENCY");
  const waiting = shared.filter((one) => one.topic !== "EMERGENCY" && one.status === "OPEN");
  const open = refunds.data.filter((one) => one.booking.startsWith("CS-") && (one.status === "REQUESTED" || one.status === "FAILED"));
  const { carOwners, sharedCars } = checks.data;
  const since = (oldest?: string) => oldest && t("reviewOldest", { date: dayOf(oldest) });
  const cards = [
    { title: "adminCarOwners", to: "/car-owners", count: carOwners.count, more: since(carOwners.oldest) },
    { title: "adminSharedCars", to: "/shared-cars", count: sharedCars.count, more: since(sharedCars.oldest) },
    { title: "todayRefunds", to: "/refunds", count: open.length, more: open.length > 0 && t("todayRefundsTotal", { amount: money(open.reduce((sum, one) => sum + one.amount, 0)) }) },
    { title: "todayReports", to: "/help", count: waiting.length, more: undefined },
  ] as const;
  return (
    <div className="flex max-w-5xl flex-col gap-5">
      <h1 className="text-2xl font-bold">{t("todayTitle")}</h1>
      <p className="text-muted">{t("todayHelp")}</p>
      <div className="grid gap-4 sm:grid-cols-2">
        {cards.map(({ title, to, count, more }) => (
          <Card key={title} className="flex flex-col gap-1.5 p-5">
            <h2 className="text-lg font-bold">{t(title)}</h2>
            <p className="font-semibold">{count === 0 ? t("reviewNoneWaiting") : t("reviewWaiting", { count })}</p>
            {more && <p className="text-muted">{more}</p>}
            <Button asChild variant="outline" className="mt-2 self-start">
              <Link to={to} aria-label={`${t("reviewSee")}: ${t(title)}`}>
                {t("reviewSee")}
              </Link>
            </Button>
          </Card>
        ))}
      </div>
      <Panel title={t("todayNow")}>
        {urgent.length + waiting.length === 0 ? (
          <p className="text-muted">{t("todayNowNone")}</p>
        ) : (
          <ul className="flex flex-col gap-3">
            {[...urgent, ...waiting].map((one) => (
              <li key={one.id}>
                <CaseLink one={one} />
              </li>
            ))}
          </ul>
        )}
      </Panel>
      <OnTheRoad />
    </div>
  );
}

function OnTheRoad() {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const { name } = usePlaceName();
  const { data, error, refetch } = useQuery({
    queryKey: ["car-trips", "on-the-road"],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/admin/car-sharing/trips", { params: { query: { period: "UNDERWAY" } }, signal })).data ?? [],
    refetchInterval: REFRESH,
    retry: false,
  });
  return (
    <Panel title={t("todayRoad")}>
      {!data ? (
        <Waiting part error={error} retry={refetch} own={own} />
      ) : data.length === 0 ? (
        <p className="text-muted">{t("todayRoadNone")}</p>
      ) : (
        <ul className="flex flex-col divide-y divide-line">
          {data.map((trip) => (
            <li key={trip.id} className="flex flex-wrap items-center justify-between gap-x-4 gap-y-1 py-3 first:pt-0 last:pb-0">
              <span className="flex min-w-0 flex-1 basis-60 flex-col">
                <span className="font-semibold">{t("findTitle", { from: name(trip.from), to: name(trip.to) })}</span>
                <span className="text-sm text-muted">
                  {[dayTime(trip.departsAt), `${trip.vehicle}, ${trip.registrationNumber}`, t("deskBooked", { booked: trip.bookedSeats, count: trip.seats })].join(" · ")}
                </span>
                <Link to={`/car-owners/${trip.ownerId}`} className={`${linkStyle} self-start`}>
                  {trip.owner}
                </Link>
              </span>
              <State trip={trip} />
            </li>
          ))}
        </ul>
      )}
    </Panel>
  );
}
