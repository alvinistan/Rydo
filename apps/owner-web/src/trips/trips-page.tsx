import { Button, cn, Panel } from "@marketplace/design-system";
import { Waiting } from "@marketplace/web-core";
import { useState } from "react";
import { useTranslation } from "react-i18next";
import { Link } from "react-router";
import { useCompany, useTrips } from "../api";
import { NoCompany } from "../no-company";
import { TripTable } from "./trip-table";
import { type Group, groupNames, groupOf, groups } from "./trips";

export function TripsPage() {
  const { t } = useTranslation();
  const company = useCompany();
  const trips = useTrips(Boolean(company.data));
  const [group, setGroup] = useState<Group>("coming");
  if (company.data === null) return <NoCompany />;
  if (!trips.data) return <Waiting error={company.error ?? trips.error} retry={() => (company.data ? trips.refetch() : company.refetch())} />;
  const now = new Date();
  const shown = trips.data.filter((trip) => groupOf(trip, now) === group);
  // The newest first where the trips are over.
  if (group === "finished" || group === "cancelled") shown.reverse();
  return (
    <div className="flex max-w-6xl flex-col gap-5">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <h1 className="text-2xl font-bold">{t("tripTrips")}</h1>
        <NewTripButton />
      </div>
      <div role="group" aria-label={t("tripTrips")} className="flex flex-wrap gap-2">
        {groups.map((g) => (
          <button
            key={g}
            type="button"
            aria-pressed={g === group}
            onClick={() => setGroup(g)}
            className={cn("min-h-11 cursor-pointer rounded-xl border border-line px-4 text-sm font-semibold", g === group ? "bg-navy text-white" : "bg-surface")}
          >
            {t(groupNames[g])}
          </button>
        ))}
      </div>
      <Panel title={t(groupNames[group])} className="p-0">
        {shown.length === 0 ? <p className="p-5 text-muted">{t("tripNone")}</p> : <TripTable trips={shown} />}
      </Panel>
    </div>
  );
}

export function NewTripButton() {
  const { t } = useTranslation();
  return (
    <Button asChild>
      <Link to="/new-return-trip">{t("tripNew")}</Link>
    </Button>
  );
}
