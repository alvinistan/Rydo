import { Button, Panel, Pill } from "@marketplace/design-system";
import { api, Failure, Field, payoutErrors, useDates, Waiting } from "@marketplace/web-core";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { useState } from "react";
import { useTranslation } from "react-i18next";

const errors = { ...payoutErrors, PAYOUT_HELD_ALREADY: "errorHeldAlready", PAYOUT_NOT_HELD: "errorNotHeld", OWN_CHECK: "reviewErrorOwn" } as const;

/** Stops the money of a car owner while a report is looked at, and lets it go on. */
export function PayoutHold({ ownerId }: { ownerId: string }) {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const queries = useQueryClient();
  const [reason, setReason] = useState("");
  const path = { params: { path: { id: ownerId } } };
  const holds = useQuery({
    queryKey: ["payouts", "holds", ownerId],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/admin/car-sharing/owners/{id}/payout-holds", { ...path, signal })).data,
    retry: false,
  });
  const change = useMutation({
    mutationFn: (why?: string) =>
      why === undefined
        ? api.POST("/api/v1/admin/car-sharing/owners/{id}/payout-holds/release", path)
        : api.POST("/api/v1/admin/car-sharing/owners/{id}/payout-holds", { ...path, body: { reason: why } }),
    onSuccess: () => setReason(""),
    onSettled: () => queries.invalidateQueries({ queryKey: ["payouts"] }),
  });
  if (!holds.data) return <Waiting part error={holds.error} retry={holds.refetch} own={errors} />;
  const open = holds.data.find((hold) => !hold.releasedAt);
  const past = holds.data.filter((hold) => hold.releasedAt);
  return (
    <Panel title={t("holdTitle")} action={open && <Pill tone="wait">{t("payOnHold")}</Pill>}>
      <p className="text-muted">{t("holdHelp")}</p>
      <Failure error={change.error} own={errors} />
      {open ? (
        <>
          <p>
            <span className="font-semibold">{open.reason}</span>
            <br />
            {t("holdSince", { day: dayTime(open.placedAt), name: open.placedBy })}
          </p>
          <Button className="self-start" disabled={change.isPending} onClick={() => change.mutate(undefined)}>
            {t("holdRelease")}
          </Button>
        </>
      ) : (
        <form
          className="flex flex-col gap-3"
          onSubmit={(event) => {
            event.preventDefault();
            change.mutate(reason.trim());
          }}
        >
          <Field label={t("holdReason")} maxLength={300} value={reason} onChange={(event) => setReason(event.target.value)} />
          <Button type="submit" variant="outline" className="self-start" disabled={reason.trim().length < 3 || change.isPending}>
            {t("holdPlace")}
          </Button>
        </form>
      )}
      {past.length > 0 && (
        <ul className="flex flex-col gap-2 text-sm">
          {past.map((hold) => (
            <li key={hold.id}>
              <span className="font-semibold">{hold.reason}</span>
              <br />
              <span className="text-muted">{t("holdPast", { from: dayTime(hold.placedAt), until: dayTime(hold.releasedAt ?? ""), name: hold.releasedBy ?? "" })}</span>
            </li>
          ))}
        </ul>
      )}
    </Panel>
  );
}
