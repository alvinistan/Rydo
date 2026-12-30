import { Button, Panel } from "@marketplace/design-system";
import { api, Failure, Field, Waiting } from "@marketplace/web-core";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { useState } from "react";
import { useTranslation } from "react-i18next";

const KEY = ["model-requests"];
const answers = { OPEN: "shareModelOpen", ADDED: "shareModelAdded", REFUSED: "shareModelRefused" } as const;

/** For owners whose car model is not in the list. An admin adds it. */
export function MissingModel() {
  const { t } = useTranslation();
  const queries = useQueryClient();
  const requests = useQuery({ queryKey: KEY, queryFn: async ({ signal }) => (await api.GET("/api/v1/car-sharing/model-requests", { signal })).data ?? [], retry: false });
  const [model, setModel] = useState("");
  const [checked, setChecked] = useState(false);
  const ask = useMutation({
    mutationFn: () => api.POST("/api/v1/car-sharing/model-requests", { body: { model: model.trim() } }),
    onSuccess: ({ data }) => {
      queries.setQueryData(KEY, data);
      setModel("");
      setChecked(false);
    },
  });
  const wrong = model.trim().length < 2;
  if (!requests.data) return <Waiting part error={requests.error} retry={requests.refetch} />;
  return (
    <Panel title={t("shareNoModel")}>
      {requests.data.map((request) => (
        <div key={request.id} className="flex flex-col">
          <span className="font-semibold wrap-anywhere">{request.model}</span>
          <span className="text-muted">{t(answers[request.status])}</span>
        </div>
      ))}
      <form
        noValidate
        className="flex flex-col items-start gap-4"
        onSubmit={(event) => {
          event.preventDefault();
          setChecked(true);
          if (!wrong) ask.mutate();
        }}
      >
        <Field label={t("shareModelName")} maxLength={100} value={model} onChange={(e) => setModel(e.target.value)} error={checked && wrong ? t("errorNeeded") : undefined} />
        <Failure error={ask.error} />
        <Button type="submit" variant="outline" disabled={ask.isPending}>
          {t("shareModelAsk")}
        </Button>
      </form>
    </Panel>
  );
}
