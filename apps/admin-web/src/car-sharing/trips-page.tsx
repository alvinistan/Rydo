import type { components } from "@marketplace/api-client";
import { Button, Card, Pill } from "@marketplace/design-system";
import { api, Failure, Field, useDates, useMoney, usePlaceName, Waiting } from "@marketplace/web-core";
import { keepPreviousData, useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { useState } from "react";
import { useTranslation } from "react-i18next";
import { Link } from "react-router";
import { linkStyle, Rows, Search, useSearch } from "./desk";

type Trip = components["schemas"]["AdminCarTrip"];
type Decision = "hide" | "show" | "cancel";

const ROOT = "/api/v1/admin/car-sharing/trips";
const errors = { FORBIDDEN: "errorAdminOnly", TRIP_STATUS_WRONG: "deskChanged" } as const;

/** Every trip that car owners have published. */
export function TripsPage() {
  const { t } = useTranslation();
  const search = useSearch();
  const { data, error, refetch } = useQuery({
    queryKey: ["car-trips", search.query],
    queryFn: async ({ signal }) => (await api.GET(ROOT, { params: { query: search.query }, signal })).data ?? [],
    placeholderData: keepPreviousData,
    retry: false,
  });
  return (
    <div className="flex max-w-5xl flex-col gap-5">
      <h1 className="text-2xl font-bold">{t("deskTrips")}</h1>
      <p className="text-muted">{t("deskTripsHelp")}</p>
      <Search search={search} label="deskTripsFind" />
      {data ? <Rows rows={data}>{(trip) => <TripCard trip={trip} />}</Rows> : <Waiting part error={error} retry={refetch} own={errors} />}
    </div>
  );
}

export function State({ trip }: { trip: Trip }) {
  const { t } = useTranslation();
  if (trip.status === "CANCELLED") return <Pill tone="bad">{t("tripCancelled")}</Pill>;
  if (trip.status === "COMPLETED") return <Pill tone="plain">{t("tripFinished")}</Pill>;
  if (trip.status === "IN_PROGRESS") return <Pill tone="good">{t("tripOnRoad")}</Pill>;
  if (trip.withdrawnReason) return <Pill tone="bad">{t("deskOffSale")}</Pill>;
  return new Date(trip.departsAt) > new Date() ? <Pill tone="good">{t("deskOnSale")}</Pill> : <Pill tone="wait">{t("deskNotStarted")}</Pill>;
}

function TripCard({ trip }: { trip: Trip }) {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const { name } = usePlaceName();
  const money = useMoney();
  const queries = useQueryClient();
  const [asks, setAsks] = useState<"hide" | "cancel">();
  const [reason, setReason] = useState("");
  const change = useMutation({
    mutationFn: async (decision: Decision) => {
      const params = { path: { id: trip.id } };
      const body = { reason: reason.trim() };
      if (decision === "show") return api.POST(`${ROOT}/{id}/show`, { params });
      return decision === "hide" ? api.POST(`${ROOT}/{id}/hide`, { params, body }) : api.POST(`${ROOT}/{id}/cancel`, { params, body });
    },
    onSuccess: () => {
      setAsks(undefined);
      setReason("");
      return Promise.all([queries.invalidateQueries({ queryKey: ["car-trips"] }), queries.invalidateQueries({ queryKey: ["car-bookings"] })]);
    },
  });
  const planned = trip.status === "PUBLISHED";
  const ahead = new Date(trip.departsAt) > new Date();
  const title = t("findTitle", { from: name(trip.from), to: name(trip.to) });
  const about = (action: string) => `${action}: ${trip.reference}`;
  return (
    <Card className="flex flex-col gap-2 p-5">
      <div className="flex flex-wrap items-center justify-between gap-x-4 gap-y-2">
        <h2 className="text-lg font-bold">{title}</h2>
        <span className="flex flex-wrap gap-2">
          {trip.weekly && <Pill tone="plain">{t("deskWeekly")}</Pill>}
          <State trip={trip} />
        </span>
      </div>
      <p>{[dayTime(trip.departsAt), t("deskBooked", { booked: trip.bookedSeats, count: trip.seats })].join(" · ")}</p>
      <p className="text-muted">
        {[trip.reference, t("deskASeat", { amount: money(trip.seatPrice) }), t(trip.negotiable ? "deskOffersYes" : "deskOffersNo")].join(" · ")}
      </p>
      <p className="flex flex-wrap gap-x-5">
        <Link to={`/car-owners/${trip.ownerId}`} className={linkStyle}>
          {trip.owner}
        </Link>
        <Link to={`/shared-cars/${trip.vehicleId}`} className={linkStyle}>
          {`${trip.vehicle}, ${trip.registrationNumber}`}
        </Link>
      </p>
      {trip.withdrawnReason && <p className="wrap-anywhere text-danger">{trip.withdrawnReason}</p>}
      <Failure error={change.error} own={errors} />
      {planned && !asks && (
        <div className="flex flex-wrap gap-3">
          {ahead && (
            <Button
              variant="outline"
              aria-label={about(t(trip.withdrawnReason ? "deskShow" : "deskHide"))}
              disabled={change.isPending}
              onClick={() => (trip.withdrawnReason ? change.mutate("show") : setAsks("hide"))}
            >
              {t(trip.withdrawnReason ? "deskShow" : "deskHide")}
            </Button>
          )}
          <Button variant="outline" aria-label={about(t("deskCancel"))} disabled={change.isPending} onClick={() => setAsks("cancel")}>
            {t("deskCancel")}
          </Button>
        </div>
      )}
      {asks && (
        <form
          className="flex flex-col gap-3"
          onSubmit={(event) => {
            event.preventDefault();
            change.mutate(asks);
          }}
        >
          {asks === "cancel" && <p className="font-semibold">{t("deskCancelSure")}</p>}
          <Field label={t("deskReason")} maxLength={200} value={reason} onChange={(event) => setReason(event.target.value)} />
          <div className="flex flex-wrap gap-3">
            <Button type="submit" disabled={!reason.trim() || change.isPending}>
              {t(asks === "hide" ? "deskHide" : "deskCancel")}
            </Button>
            <Button variant="outline" onClick={() => setAsks(undefined)}>
              {t("ownBack")}
            </Button>
          </div>
        </form>
      )}
    </Card>
  );
}
