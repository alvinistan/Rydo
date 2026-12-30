import { Button, Panel } from "@marketplace/design-system";
import { api, Failure, moveErrors, MoveView, useChange, Waiting } from "@marketplace/web-core";
import { useQuery } from "@tanstack/react-query";
import { useTranslation } from "react-i18next";
import { Link, useParams } from "react-router";
import { tripErrors } from "./trips";

export function MovePage() {
  const { id = "" } = useParams();
  const { t } = useTranslation();
  const path = { params: { path: { id } } };
  const plan = useQuery({
    // Below the key of trips, so that every change of a trip loads it again.
    queryKey: ["trips", id, "transfers"],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/trips/{id}/transfers", { ...path, signal })).data,
    // Passengers book, and those who were moved answer.
    refetchInterval: 30_000,
    retry: false,
  });
  const move = useChange((toTripId: string) => api.POST("/api/v1/trips/{id}/transfers", { ...path, body: { toTripId } }));
  if (!plan.data) return <Waiting error={plan.error} retry={plan.refetch} own={tripErrors} />;
  const moved = plan.data.moved.length > 0;
  return (
    <MoveView
      plan={plan.data}
      title={t("moveTitle")}
      busy={move.isPending}
      onMove={(to) => move.mutate(to)}
      failure={<Failure error={move.error} own={moveErrors} />}
      stay={
        <Button variant="outline" asChild>
          <Link to={`/trips/${id}`}>{t(plan.data.problem || moved ? "ownBack" : "moveRun")}</Link>
        </Button>
      }
      after={
        plan.data.problem === "NOT_ON_SALE" && (
          <Panel title={t("tripDetails")}>
            <p className="text-muted">{t("moveClosed")}</p>
            <div className="flex">
              <Button asChild>
                <Link to="/new-return-trip">{t("tripNew")}</Link>
              </Button>
            </div>
          </Panel>
        )
      }
    />
  );
}
