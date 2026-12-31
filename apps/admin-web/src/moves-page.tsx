import { Button, Facts, Panel } from "@marketplace/design-system";
import { api, Failure, moveErrors, type MovePlan, MoveView, useChange, useDates, useMoney, usePlaceName, Waiting } from "@marketplace/web-core";
import { useQuery } from "@tanstack/react-query";
import { useTranslation } from "react-i18next";
import { Link, useParams } from "react-router";

const errors = { FORBIDDEN: "errorAdminOnly", TRIP_NOT_FOUND: "notFoundTitle" } as const;

type Money = NonNullable<MovePlan["moved"][number]["money"]>;

/** Trips with few bookings whose passengers fit in another van. */
export function useFewBookings() {
  return useQuery({
    queryKey: ["trips", "few"],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/admin/transfers", { signal })).data ?? [],
    refetchInterval: 60_000,
    retry: false,
  });
}

export function MovesPage() {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const { name } = usePlaceName();
  const { data, error, refetch } = useFewBookings();
  if (!data) return <Waiting error={error} retry={refetch} own={errors} />;
  return (
    <div className="flex max-w-4xl flex-col gap-5">
      <h1 className="text-2xl font-bold">{t("adminMoves")}</h1>
      <Panel title={t("moveFew")}>
        {data.length === 0 && <p className="text-muted">{t("adminMovesNone")}</p>}
        <ul className="flex flex-col divide-y divide-line empty:hidden">
          {data.map((plan) => (
            <li key={plan.tripId} className="flex flex-col py-3 first:pt-0 last:pb-0">
              <Link to={`/transfers/${plan.tripId}`} className="inline-flex min-h-11 items-center self-start font-semibold text-blue-dark underline">
                {`${plan.company}, ${name(plan.from)} – ${name(plan.to)}`}
              </Link>
              <span className="text-sm text-muted">{`${dayTime(plan.departsAt)} · ${t("tripSeatsSold")}: ${t("tripSold", { sold: plan.passengers, count: plan.seats })}`}</span>
            </li>
          ))}
        </ul>
      </Panel>
    </div>
  );
}

export function MovePage() {
  const { id = "" } = useParams();
  const { t } = useTranslation();
  const path = { params: { path: { id } } };
  const plan = useQuery({
    queryKey: ["trips", id, "transfers"],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/admin/trips/{id}/transfers", { ...path, signal })).data,
    refetchInterval: 30_000,
    retry: false,
  });
  const move = useChange((toTripId: string) => api.POST("/api/v1/admin/trips/{id}/transfers", { ...path, body: { toTripId } }));
  if (!plan.data) return <Waiting error={plan.error} retry={plan.refetch} own={errors} />;
  const { company, moved, problem } = plan.data;
  return (
    <MoveView
      plan={plan.data}
      title={t("moveFrom", { company })}
      busy={move.isPending}
      onMove={(to) => move.mutate(to)}
      failure={<Failure error={move.error} own={moveErrors} />}
      stay={
        <Button variant="outline" asChild>
          <Link to="/transfers">{t(problem || moved.length > 0 ? "ownBack" : "moveLeave")}</Link>
        </Button>
      }
      about={(target) => target.money && <Shares money={target.money} from={company} fromGets={target.firstCompanyGets} to={target.company} />}
      after={
        moved.length > 0 && (
          <>
            {moved.map((booking) => booking.money && <Shares key={booking.reference} money={booking.money} booking={booking.reference} />)}
            <Button variant="outline" asChild className="self-start">
              <Link to={`/trips/${id}/money`}>{t("tripMoneyTitle")}</Link>
            </Button>
          </>
        )
      }
    />
  );
}

/** Who gets which part of what the customers paid. */
function Shares({ money, booking, from, fromGets, to }: { money: Money; booking?: string; from?: string; fromGets?: number; to?: string }) {
  const { t } = useTranslation();
  const show = useMoney();
  const difference = money.differenceToPlatform;
  return (
    <Panel title={booking ? `${t("moveMoney")}, ${booking}` : t("moveMoney")}>
      <Facts
        rows={[
          [t("movePaid"), show(money.customersPaid)],
          [t("moveCommission"), show(money.commission)],
          [t("moveLeft"), show(money.customersPaid - money.commission)],
          [to ? t("moveReceives", { company: to }) : t("moveNewCompany"), show(money.receives)],
          [t("moveDifference"), show(money.difference)],
          [from ? t("moveReceives", { company: from }) : "", fromGets === undefined ? undefined : show(fromGets)],
          [t("movePlatform"), difference === undefined ? undefined : show(money.commission + difference)],
        ]}
      />
      {difference === undefined && money.difference > 0 && <p className="text-orange-text">{t("moveDifferenceOpen")}</p>}
      <p className="text-sm text-muted">{t("moveOnce")}</p>
      {booking && (
        <Link to={`/bookings/${booking}/money`} className="inline-flex min-h-11 items-center self-start font-semibold text-blue-dark underline">
          {t("moneyRecord")}
        </Link>
      )}
    </Panel>
  );
}
