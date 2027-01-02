import { Button, Panel, Pill, type PillTone } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { amount } from "@marketplace/shared-types";
import type { components } from "@marketplace/api-client";
import { api, type Charge, chargeKinds, Failure, Field, useChange, useMoney, Waiting } from "@marketplace/web-core";
import { useQuery } from "@tanstack/react-query";
import { type SyntheticEvent, useState } from "react";
import { useTranslation } from "react-i18next";
import { tripErrors } from "./trips";

type Limit = components["schemas"]["ChargeLimit"];

const states = {
  PENDING_APPROVAL: ["extraAsked", "wait"],
  APPROVED: ["extraApproved", "wait"],
  REJECTED: ["extraRejected", "bad"],
  WITHDRAWN: ["extraTakenBack", "plain"],
  PAID: ["extraPaid", "good"],
} as const satisfies Record<Charge["status"], [MessageKey, PillTone]>;

/** Extra charges of a van that one group has hired. The company asks, and only the passenger can approve. */
export function TripExtras({ trip }: { trip: string }) {
  const { t } = useTranslation();
  const money = useMoney();
  const [asking, setAsking] = useState(false);
  const charges = useQuery({
    // Below the key of trips, so that every change of a trip loads it again.
    queryKey: ["trips", trip, "charges"],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/trips/{id}/additional-charges", { params: { path: { id: trip } }, signal })).data ?? [],
    refetchInterval: 30_000,
    retry: false,
  });
  const settings = useQuery({
    queryKey: ["trips", trip, "charge-settings"],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/trips/{id}/additional-charges/settings", { params: { path: { id: trip } }, signal })).data,
    retry: false,
  });
  const takeBack = useChange((id: string) => api.POST("/api/v1/additional-charges/{id}/withdraw", { params: { path: { id } } }));
  if (!charges.data) return <Waiting part error={charges.error} retry={charges.refetch} own={tripErrors} />;
  const kinds = settings.data?.kinds ?? [];
  // The admin switches extra charges on. Those from before stay here.
  if (kinds.length === 0 && charges.data.length === 0) return null;
  return (
    <Panel title={t("extraMany")}>
      <ul className="flex flex-col gap-4 empty:hidden">
        {charges.data.map((charge) => {
          const [state, tone] = states[charge.status];
          return (
            <li key={charge.id} className="flex flex-wrap items-center gap-x-4 gap-y-2">
              <div className="min-w-0 flex-1 basis-60">
                <p className="font-semibold">{`${t(chargeKinds[charge.type])}, ${money(charge.amount)}`}</p>
                <p className="wrap-anywhere text-muted">{charge.note}</p>
              </div>
              <Pill tone={tone}>{t(state)}</Pill>
              {(charge.status === "PENDING_APPROVAL" || charge.status === "APPROVED") && (
                <Button variant="outline" disabled={takeBack.isPending} onClick={() => takeBack.mutate(charge.id)}>
                  {t("extraBack")}
                </Button>
              )}
            </li>
          );
        })}
      </ul>
      <Failure error={takeBack.error} own={tripErrors} />
      {kinds.length === 0 ? null : asking ? (
        <AskForm trip={trip} kinds={kinds} onDone={() => setAsking(false)} />
      ) : (
        <div className="flex">
          <Button onClick={() => setAsking(true)}>{t("extraTitle")}</Button>
        </div>
      )}
    </Panel>
  );
}

function AskForm({ trip, kinds, onDone }: { trip: string; kinds: Limit[]; onDone: () => void }) {
  const { t } = useTranslation();
  const money = useMoney();
  const [type, setType] = useState<Charge["type"]>();
  const [sum, setSum] = useState("");
  const [note, setNote] = useState("");
  const [checked, setChecked] = useState(false);
  const send = useChange((body: { tripId: string; type: Charge["type"]; note: string; amount: number }) => api.POST("/api/v1/additional-charges", { body }));
  const price = amount(sum);
  const submit = (event: SyntheticEvent) => {
    event.preventDefault();
    setChecked(true);
    if (type && price && note.trim()) send.mutate({ tripId: trip, type, note: note.trim(), amount: price }, { onSuccess: onDone });
  };
  return (
    <form noValidate onSubmit={submit} className="flex flex-col gap-4 rounded-xl bg-canvas p-4">
      <fieldset className="flex flex-wrap gap-x-5">
        <legend className="font-semibold">{t("extraWhat")}</legend>
        {kinds.map(({ type: one, maximum }) => (
          <label key={one} className="flex min-h-11 cursor-pointer items-center gap-2">
            <input type="radio" name="charge" className="size-5 shrink-0 accent-blue" checked={type === one} onChange={() => setType(one)} />
            {t("extraMost", { kind: t(chargeKinds[one]), amount: money(maximum) })}
          </label>
        ))}
      </fieldset>
      <div className="grid gap-4 sm:grid-cols-2">
        <Field label={t("extraAmount")} inputMode="decimal" value={sum} onChange={(event) => setSum(event.target.value)} error={checked && !price ? t("errorAmount") : undefined} />
        <Field label={t("extraNote")} maxLength={200} value={note} onChange={(event) => setNote(event.target.value)} />
      </div>
      <p className="rounded-xl bg-orange/10 p-4 text-orange-text">{t("extraMust")}</p>
      {checked && (!type || !note.trim()) && (
        <p role="alert" className="font-medium text-danger">
          {t("errorExtraInput")}
        </p>
      )}
      <Failure error={send.error} own={tripErrors} />
      <div className="flex flex-wrap gap-3">
        <Button type="submit" disabled={send.isPending}>
          {t("extraSend")}
        </Button>
        <Button variant="outline" onClick={onDone}>
          {t("ownBack")}
        </Button>
      </div>
    </form>
  );
}
