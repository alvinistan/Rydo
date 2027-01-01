import { Button, Facts, Panel, Pill } from "@marketplace/design-system";
import { api, SeatPlan, useDates, usePlaceName, Waiting } from "@marketplace/web-core";
import { useQuery } from "@tanstack/react-query";
import { useTranslation } from "react-i18next";
import { Link, useParams } from "react-router";
import { errors, TripState } from "./trips-page";

/** The seats of one trip and who changed what. Nothing here can be changed. */
export function TripSeatsPage() {
  const { id = "" } = useParams();
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const { name } = usePlaceName();
  const { data, error, refetch } = useQuery({
    queryKey: ["van-trips", id, "seats"],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/admin/trips/{id}/seats", { params: { path: { id } }, signal })).data,
    retry: false,
  });
  if (!data) return <Waiting error={error} retry={refetch} own={errors} />;
  const { trip, seats, changes } = data;
  const list = (labels: string[]) => (labels.length === 0 ? t("seatsNobody") : labels.join(", "));
  return (
    <div className="flex max-w-6xl flex-col gap-5">
      <Link to="/trips" className="inline-flex min-h-11 items-center self-start text-blue-dark underline">
        {t("adminTrips")}
      </Link>
      <div className="flex flex-wrap items-center gap-3">
        <h1 className="text-2xl font-bold">{t("adminTripSeats")}</h1>
        <TripState trip={trip} />
      </div>
      <p className="font-semibold">{`${name(trip.from)} – ${name(trip.to)}, ${dayTime(trip.departsAt)}`}</p>
      <div className="grid items-start gap-5 lg:grid-cols-2">
        <div className="min-w-0">
          <Panel title={t("openSeatsPlan")}>
            <SeatPlan seats={seats.places} title={t("openSeatsPlan")} />
          </Panel>
        </div>
        <div className="flex min-w-0 flex-col gap-5">
          <Panel title={t("tripSeats")}>
            <Facts
              rows={[
                [t("tripReference"), trip.reference],
                [t("payoutCompany"), trip.company],
                [t("ownVan"), `${trip.vehicle.registrationNumber}, ${trip.vehicle.title}`],
                [t("ownPassengerSeats"), String(seats.totalSeats)],
                [t("seatsAvailable"), String(seats.seats)],
                [t("seatsUnavailable"), String(seats.notForSale)],
                [t("seatsBooked"), String(seats.booked)],
                [t("seatsHeld"), seats.held === 0 ? undefined : String(seats.held)],
                [t("seatsLeft"), String(seats.free)],
                [t("openSeatsChoice"), t(seats.ownSeats ? "openSeatsOwn" : "openSeatsAsVan")],
              ]}
            />
            <div className="flex flex-wrap gap-3">
              <Button variant="outline" asChild>
                <Link to={`/trips/${trip.id}/money`}>{t("tripMoneyTitle")}</Link>
              </Button>
              <Button variant="outline" asChild>
                <Link to={`/vehicles/${trip.vehicle.id}`}>{t("ownLayout")}</Link>
              </Button>
            </div>
            <p className="text-sm text-muted">{t("adminSeatsCommission")}</p>
          </Panel>
          <Panel title={t("adminSeatChanges")}>
            {changes.length === 0 ? (
              <p className="text-muted">{t("adminSeatChangesNone")}</p>
            ) : (
              <ul className="flex flex-col gap-3">
                {changes.map((change) => (
                  <li key={change.at} className="flex flex-col gap-1">
                    <span className="flex flex-wrap items-center gap-2 font-semibold">
                      {[dayTime(change.at), change.by].filter(Boolean).join(", ")}
                      {change.onSale && <Pill tone="wait">{t("adminSeatChangeLive")}</Pill>}
                    </span>
                    <span>{change.before ? t("adminSeatChange", { before: list(change.before), after: list(change.after) }) : t("adminSeatChangeFirst", { after: list(change.after) })}</span>
                  </li>
                ))}
              </ul>
            )}
          </Panel>
        </div>
      </div>
    </div>
  );
}
