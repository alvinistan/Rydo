import { Panel } from "@marketplace/design-system";
import { api, MoveTable, useDates, usePlaceName } from "@marketplace/web-core";
import { useQuery } from "@tanstack/react-query";
import { useTranslation } from "react-i18next";
import { Link } from "react-router";

const DAY = 86_400_000;

/** Vans that are driving now. A night trip has left yesterday. */
export function OnTheRoad() {
  const { t } = useTranslation();
  const { calendarDay, dayTime, today } = useDates();
  const { name } = usePlaceName();
  const { data } = useQuery({
    queryKey: ["van-trips", "road", today],
    queryFn: async ({ signal }) => {
      const days = [calendarDay(new Date(Date.now() - DAY)), today];
      const found = await Promise.all(days.map((day) => api.GET("/api/v1/admin/trips", { params: { query: { day } }, signal })));
      return found.flatMap((one) => one.data ?? []).filter((trip) => trip.status === "IN_PROGRESS");
    },
    refetchInterval: 60_000,
    retry: false,
  });
  if (!data) return null;
  return (
    <Panel title={t("dashRoad")}>
      {data.length === 0 ? (
        <p className="text-muted">{t("dashRoadNone")}</p>
      ) : (
        <MoveTable
          head={["tripRoute", "payoutCompany", "ownVan", "tripLeavesColumn", "seatsBooked"]}
          rows={data.map((trip) => ({
            key: trip.id,
            cells: [
              <Link key="trip" to={`/trips/${trip.id}/seats`} className="inline-flex min-h-11 items-center font-semibold text-blue-dark underline">
                {`${name(trip.from)} → ${name(trip.to)}`}
              </Link>,
              trip.company,
              trip.vehicle.registrationNumber,
              dayTime(trip.departsAt),
              `${trip.booked} / ${trip.totalSeats}`,
            ],
          }))}
        />
      )}
    </Panel>
  );
}
