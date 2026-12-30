import { Button, Panel } from "@marketplace/design-system";
import { api, Failure, useDates } from "@marketplace/web-core";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { useTranslation } from "react-i18next";
import { Link } from "react-router";

const KEY = ["model-requests"];

/** Car models that owners did not find in the list. Hidden when nobody asks. */
export function MissingModels() {
  const { t } = useTranslation();
  const { dayOf } = useDates();
  const queries = useQueryClient();
  const requests = useQuery({ queryKey: KEY, queryFn: async ({ signal }) => (await api.GET("/api/v1/admin/car-sharing/model-requests", { signal })).data ?? [], retry: false });
  const decide = useMutation({
    mutationFn: ({ id, added }: { id: string; added: boolean }) =>
      api.POST("/api/v1/admin/car-sharing/model-requests/{id}/decision", { params: { path: { id } }, body: { added } }),
    onSettled: () => queries.invalidateQueries({ queryKey: KEY }),
  });
  if (!requests.data?.length) return <Failure error={requests.error} />;
  return (
    <Panel
      title={t("reviewModels")}
      action={
        <Link to="/vehicle-catalogue" className="inline-flex min-h-11 items-center text-blue-dark underline">
          {t("adminCatalogue")}
        </Link>
      }
    >
      <p className="text-muted">{t("reviewModelsHelp")}</p>
      {requests.data.map(({ id, model, sentAt }) => (
        <div key={id} className="flex flex-wrap items-center justify-between gap-3">
          <div className="flex min-w-0 flex-col">
            <span className="font-semibold wrap-anywhere">{model}</span>
            <span className="text-sm text-muted">{t("reviewSent", { date: dayOf(sentAt) })}</span>
          </div>
          <div className="flex flex-wrap gap-3">
            {([true, false] as const).map((added) => {
              const label = t(added ? "reviewModelAdded" : "reviewModelRefuse");
              return (
                <Button key={label} variant="outline" aria-label={`${label}: ${model}`} disabled={decide.isPending} onClick={() => decide.mutate({ id, added })}>
                  {label}
                </Button>
              );
            })}
          </div>
        </div>
      ))}
      <Failure error={decide.error} own={{ ALREADY_DECIDED: "reviewErrorChanged" }} />
    </Panel>
  );
}
