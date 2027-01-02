import { Button, MessagePage, Pill } from "@marketplace/design-system";
import { type Charge, chargeKinds, errorText, Field, useConfig } from "@marketplace/web-core";
import { useState } from "react";
import { useTranslation } from "react-i18next";
import { Link } from "react-router";
import { useChangeRules, useRules } from "./api";
import { type Rule } from "./rules";
import { dateIn, Part } from "./rules-page";

type Kind = Charge["type"];
type Limits = Partial<Record<Kind, number>>;
/** 0 when it is no amount. */
const amount = (text: string) => (/^\d+(\.\d{1,2})?$/.test(text.replaceAll(",", "").trim()) ? Number(text.replaceAll(",", "")) : 0);
const kinds = Object.keys(chargeKinds) as Kind[];

/** Switches extra charges of hired vans on and off, and sets what can be asked for. */
export function ExtraChargesPage() {
  const { t } = useTranslation();
  const { data, error, refetch } = useRules();
  const { data: config } = useConfig();
  if (error) {
    return (
      <MessagePage title={t("errorTitle")}>
        <p className="text-muted">{t(errorText(error))}</p>
        <Button onClick={() => void refetch()}>{t("tryAgain")}</Button>
      </MessagePage>
    );
  }
  if (!data) return <MessagePage title={t("loading")} />;
  const own = data.filter((rule) => rule.key === "EXTRA_CHARGES");
  // A saved change starts the form again from the new values.
  return <ChargesForm key={own.map((rule) => rule.id).join()} rules={own} timeZone={config?.timeZone ?? "Asia/Colombo"} />;
}

function ChargesForm({ rules, timeZone }: { rules: Rule[]; timeZone: string }) {
  const { t } = useTranslation();
  const now = rules.find((rule) => rule.status === "CURRENT")?.value;
  const limits = (now?.limits ?? {}) as Limits;
  const [on, setOn] = useState(now?.enabled === true);
  const [chosen, setChosen] = useState(() => new Set(kinds.filter((kind) => limits[kind] !== undefined)));
  const [most, setMost] = useState<Partial<Record<Kind, string>>>(() => Object.fromEntries(kinds.map((kind) => [kind, String(limits[kind] ?? "")])));
  const [startsOn, setStartsOn] = useState(() => dateIn(timeZone, Date.now()));
  const [reason, setReason] = useState("");
  const save = useChangeRules();
  const wrong = (kind: Kind) => {
    const value = amount(most[kind] ?? "");
    return chosen.has(kind) && (value < 1 || value > 1_000_000);
  };
  const noKind = on && chosen.size === 0;
  return (
    <form
      noValidate
      onSubmit={(event) => {
        event.preventDefault();
        const value = { enabled: on, limits: Object.fromEntries(kinds.filter((kind) => chosen.has(kind)).map((kind) => [kind, amount(most[kind] ?? "")])) };
        save.mutate({ scope: "EVERYONE", startsOn, changes: [{ key: "EXTRA_CHARGES", value }], ...(reason.trim() ? { reason: reason.trim() } : {}) });
      }}
      className="flex flex-col gap-5"
    >
      <div className="flex flex-wrap items-center gap-x-6">
        <h1 className="text-2xl font-bold">{t("extraMany")}</h1>
        <Pill tone={now?.enabled ? "good" : "plain"}>{t("chargesNow", { state: t(now?.enabled ? "valueOn" : "valueOff") })}</Pill>
      </div>
      {rules.some((rule) => rule.status === "PLANNED") && <p className="text-muted">{t("rulesPlanned")}</p>}
      <div className="grid items-start gap-5 xl:grid-cols-[1fr_22rem]">
        <div className="flex flex-col gap-5">
          <Part title="extraMany">
            <label className="flex min-h-11 items-center gap-3 font-medium">
              <input type="checkbox" role="switch" className="size-5 shrink-0 accent-blue" checked={on} onChange={(event) => setOn(event.target.checked)} />
              {t("chargesSwitch")}
            </label>
            <p className="text-muted">{t("chargesNote")}</p>
          </Part>
          <Part title="chargesKinds">
            <p className="text-muted">{t("chargesKindsNote")}</p>
            {kinds.map((kind) => (
              <div key={kind} className="flex flex-col gap-2 border-b border-line pb-4">
                <label className="flex min-h-11 items-center gap-3 font-medium">
                  <input
                    type="checkbox"
                    className="size-5 shrink-0 accent-blue"
                    checked={chosen.has(kind)}
                    onChange={(event) => setChosen(new Set(kinds.filter((one) => (one === kind ? event.target.checked : chosen.has(one)))))}
                  />
                  {t(chargeKinds[kind])}
                </label>
                {chosen.has(kind) && (
                  <Field
                    label={t("chargesMost", { kind: t(chargeKinds[kind]) })}
                    inputMode="decimal"
                    value={most[kind] ?? ""}
                    onChange={(event) => setMost({ ...most, [kind]: event.target.value })}
                    error={wrong(kind) ? t("errorNumber") : undefined}
                  />
                )}
              </div>
            ))}
          </Part>
        </div>
        <div className="flex flex-col gap-5">
          <Part title="rulesSave">
            <Field label={t("rulesStart")} type="date" min={dateIn(timeZone, Date.now())} value={startsOn} onChange={(event) => setStartsOn(event.target.value)} />
            <Field label={t("rulesReason")} maxLength={300} value={reason} onChange={(event) => setReason(event.target.value)} />
            {noKind && (
              <p role="alert" className="font-medium text-danger">
                {t("chargesNoKind")}
              </p>
            )}
            {save.error && (
              <p role="alert" className="font-medium text-danger">
                {t(errorText(save.error, { RULE_IN_THE_PAST: "errorPast", RULE_VALUE_INVALID: "errorNumber" }))}
              </p>
            )}
            <Button type="submit" disabled={noKind || kinds.some(wrong) || !startsOn || save.isPending}>
              {t("rulesSave")}
            </Button>
            <Button asChild variant="outline">
              <Link to="/business-rules/history">{t("rulesSeeAll")}</Link>
            </Button>
          </Part>
          <Part title="chargesAlways">
            <p>{t("chargesApproval")}</p>
            <p>{t("chargesPrice")}</p>
          </Part>
        </div>
      </div>
    </form>
  );
}
