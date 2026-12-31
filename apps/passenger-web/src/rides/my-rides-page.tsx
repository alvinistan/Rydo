import { Button, Card, Pill } from "@marketplace/design-system";
import { useDates, usePlaceName, Waiting } from "@marketplace/web-core";
import type { ReactNode } from "react";
import { useTranslation } from "react-i18next";
import { Link } from "react-router";
import { OffersToAnswer } from "./price-offers-page";
import { groupRides, isRunning, problems, type Plan, type Ride } from "./rides";
import { useCarSharingOpen, usePlans, useRides } from "./use-rides";

export function MyRidesPage() {
  const { t } = useTranslation();
  const { weekday } = useDates();
  const rides = useRides();
  const plans = usePlans();
  const open = useCarSharingOpen();
  if (!rides.data || !plans.data) return <Waiting error={rides.error ?? plans.error} retry={() => Promise.all([rides.refetch(), plans.refetch()])} />;
  const { coming, finished } = groupRides(rides.data, new Date());
  return (
    <div className="flex max-w-3xl flex-col gap-5">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <h1 className="text-2xl font-bold">{t("rideMine")}</h1>
        <Button asChild>
          <Link to="/share-your-car/trips/new">{t("rideNew")}</Link>
        </Button>
      </div>
      {open.data === false && <p className="rounded-2xl bg-orange/10 p-4 text-orange-text">{t("rideClosedOwner")}</p>}
      <OffersToAnswer />
      {coming.length + finished.length + plans.data.length === 0 && <p className="text-muted">{t("rideNone")}</p>}
      {coming.length > 0 && (
        <Group title={t("tripComing")}>
          {coming.map((ride) => (
            <RideCard key={ride.id} ride={ride} />
          ))}
        </Group>
      )}
      {plans.data.length > 0 && (
        <Group title={t("rideWeekly")}>
          {plans.data.map((plan) => (
            <PlanCard key={plan.id} plan={plan} days={plan.weekdays.map(weekday).join(", ")} />
          ))}
        </Group>
      )}
      {finished.length > 0 && (
        <Group title={t("tripFinished")}>
          {finished.map((ride) => (
            <RideCard key={ride.id} ride={ride} finished />
          ))}
        </Group>
      )}
      <Link to="/share-your-car/offers" className="inline-flex min-h-11 items-center self-start font-semibold text-blue-dark underline">
        {t("offerReceived")}
      </Link>
      <Link to="/share-your-car/reviews" className="inline-flex min-h-11 items-center self-start font-semibold text-blue-dark underline">
        {t("rateReviews")}
      </Link>
      <Link to="/share-your-car/earnings" className="inline-flex min-h-11 items-center self-start font-semibold text-blue-dark underline">
        {t("rideEarnTitle")}
      </Link>
      <Link to="/share-your-car" className="inline-flex min-h-11 items-center self-start font-semibold text-blue-dark underline">
        {t("shareMyCars")}
      </Link>
    </div>
  );
}

function Group({ title, children }: { title: string; children: ReactNode }) {
  return (
    <section className="flex flex-col gap-3">
      <h2 className="text-xl font-bold">{title}</h2>
      {children}
    </section>
  );
}

function Row({ to, title, pill, route, children }: { to: string; title: string; pill: ReactNode; route: string; children?: ReactNode }) {
  return (
    <Link to={to}>
      <Card className="flex flex-col gap-1.5 p-4 hover:border-blue">
        <span className="flex flex-wrap items-center justify-between gap-2">
          <span className="font-bold">{title}</span>
          {pill}
        </span>
        <span>{route}</span>
        {children}
      </Card>
    </Link>
  );
}

export function RideCard({ ride, finished = false, children }: { ride: Ride; finished?: boolean; children?: ReactNode }) {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const { name } = usePlaceName();
  return (
    <Row
      to={`/share-your-car/trips/${ride.id}`}
      title={dayTime(ride.departsAt)}
      pill={finished ? <Pill tone="plain">{t("tripFinished")}</Pill> : <RidePill ride={ride} />}
      route={t("findTitle", { from: name(ride.from), to: name(ride.to) })}
    >
      <span className="text-muted">{`${ride.vehicle}, ${t("rideSold", { booked: ride.bookedSeats, count: ride.seats })}`}</span>
      {children}
      {ride.problem && <span className="text-orange-text">{t(problems[ride.problem])}</span>}
      {isRunning(ride, new Date()) && new Date(ride.arrivesAt) < new Date() && <span className="text-orange-text">{t("rideToFinish")}</span>}
    </Row>
  );
}

export function RidePill({ ride }: { ride: Pick<Ride, "status" | "planId" | "withdrawnReason"> }) {
  const { t } = useTranslation();
  if (ride.status === "DRAFT") return <Pill tone="wait">{t("tripDraft")}</Pill>;
  if (ride.status === "CANCELLED") return <Pill tone="bad">{t(ride.planId ? "rideSkipped" : "tripCancelled")}</Pill>;
  if (ride.status === "IN_PROGRESS") return <Pill tone="good">{t("tripOnRoad")}</Pill>;
  if (ride.status === "COMPLETED") return <Pill tone="plain">{t("tripFinished")}</Pill>;
  if (ride.withdrawnReason) return <Pill tone="bad">{t("rideOffSalePill")}</Pill>;
  return <Pill tone="good">{t("ridePublished")}</Pill>;
}

function PlanCard({ plan, days }: { plan: Plan; days: string }) {
  const { t } = useTranslation();
  const { dayOfWeek } = useDates();
  const { name } = usePlaceName();
  const place = (id: string) => plan.places.find((one) => one.id === id);
  const from = place(plan.journey.fromId);
  const to = place(plan.journey.toId);
  const next = plan.days.find((day) => day.status === "PUBLISHED");
  const waiting = plan.days.find((day) => day.problem);
  return (
    <Row
      to={`/share-your-car/weekly/${plan.id}`}
      title={`${days}, ${plan.leaves}`}
      pill={<Pill tone="plain">{t("rideWeeklyOne")}</Pill>}
      route={from && to ? t("findTitle", { from: name(from), to: name(to) }) : ""}
    >
      {next && <span className="text-muted">{`${t("tripNext")}: ${dayOfWeek(next.date)}`}</span>}
      {!next && waiting?.problem && <span className="text-orange-text">{t(problems[waiting.problem])}</span>}
    </Row>
  );
}
