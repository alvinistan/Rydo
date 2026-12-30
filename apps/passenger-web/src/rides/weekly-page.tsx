import { Button, Card, Panel, Pill } from "@marketplace/design-system";
import { api, Failure, useChange, useDates, usePlaceName, Waiting } from "@marketplace/web-core";
import { useState } from "react";
import { useTranslation } from "react-i18next";
import { Link, useNavigate, useParams } from "react-router";
import { RidePill } from "./my-rides-page";
import { RideEditor } from "./ride-form";
import { type Plan, problems, rideErrors } from "./rides";
import { Sure } from "./sure";
import { usePlan } from "./use-rides";

export function WeeklyPage() {
  const { id = "" } = useParams();
  const { data, error, refetch } = usePlan(id);
  return data ? <Weekly plan={data} /> : <Waiting error={error} retry={refetch} own={rideErrors} />;
}

function Weekly({ plan }: { plan: Plan }) {
  const { t } = useTranslation();
  const { weekday, dayOfWeek } = useDates();
  const { name } = usePlaceName();
  const navigate = useNavigate();
  const [editing, setEditing] = useState(false);
  const end = useChange(() => api.POST("/api/v1/car-sharing/owner/plans/{id}/end", { params: { path: { id: plan.id } } }));
  const place = (id: string) => plan.places.find((one) => one.id === id);
  const from = place(plan.journey.fromId);
  const to = place(plan.journey.toId);
  if (editing) {
    return (
      <div className="flex max-w-3xl flex-col gap-5">
        <h1 className="text-2xl font-bold">{t("rideEdit")}</h1>
        <RideEditor plan={plan} onDone={() => setEditing(false)} />
      </div>
    );
  }
  return (
    <div className="flex max-w-3xl flex-col gap-5">
      <Link to="/share-your-car/trips" className="inline-flex min-h-11 items-center self-start font-semibold text-blue-dark underline">
        {t("rideMine")}
      </Link>
      <h1 className="text-2xl font-bold">
        {from && to ? t("findTitle", { from: name(from), to: name(to) }) : t("rideWeeklyOne")}
        <span className="block text-base font-normal text-muted">{`${plan.weekdays.map(weekday).join(", ")}, ${plan.leaves}`}</span>
        <span className="block text-base font-normal text-muted">{plan.vehicle}</span>
      </h1>
      <Panel title={t("serviceNextDays")}>
        {plan.days.length === 0 && <p className="text-muted">{t("serviceNoDays")}</p>}
        <ul className="flex flex-col">
          {plan.days.map((day) => (
            <li key={day.date} className="flex flex-col gap-1 border-b border-line py-2 last:border-0">
              <span className="flex flex-wrap items-center justify-between gap-2">
                {day.tripId ? (
                  <Link to={`/share-your-car/trips/${day.tripId}`} className="inline-flex min-h-11 items-center font-semibold text-blue-dark underline">
                    {dayOfWeek(day.date)}
                  </Link>
                ) : (
                  <span className="font-semibold">{dayOfWeek(day.date)}</span>
                )}
                {day.status ? <RidePill ride={{ status: day.status, planId: plan.id }} /> : <Pill tone="wait">{t("tripNotOnSale")}</Pill>}
              </span>
              {day.status === "PUBLISHED" && <span className="text-sm text-muted">{t("rideSold", { booked: day.bookedSeats ?? 0, count: day.seats ?? 0 })}</span>}
              {day.problem && <span className="text-sm text-orange-text">{t(problems[day.problem])}</span>}
            </li>
          ))}
        </ul>
      </Panel>
      <Card className="flex flex-col gap-3 p-5">
        <p className="text-muted">{t("serviceChangeNote")}</p>
        <Failure error={end.error} own={rideErrors} />
        <div className="flex flex-wrap items-start gap-3">
          <Button variant="outline" disabled={end.isPending} onClick={() => setEditing(true)}>
            {t("rideEdit")}
          </Button>
          <Sure action={t("rideEnd")} question={t("rideEndSure")} disabled={end.isPending} onSure={() => end.mutate(undefined, { onSuccess: () => void navigate("/share-your-car/trips") })} />
        </div>
      </Card>
    </div>
  );
}
