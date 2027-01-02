import { Button, Card, Facts, Panel, Pill } from "@marketplace/design-system";
import { Failure, Field, MoveTable, useConfig, useDates, useMoney, usePlaceName, Waiting } from "@marketplace/web-core";
import { useState } from "react";
import { useTranslation } from "react-i18next";
import { Link } from "react-router";
import { useChangeRules, useRules } from "../rules/api";
import type { Rule } from "../rules/rules";
import { dateIn } from "../rules/rules-page";
import { type DeskHold, errors, holdStates, useHolds } from "./api";

/** Held tickets of all passengers, and the rules for holding and moving. */
export function HoldsPage() {
  const { t } = useTranslation();
  const holds = useHolds();
  const rules = useRules();
  const { data: config } = useConfig();
  const own = rules.data?.filter((rule) => rule.key === "PASSENGER_CHANGES");
  return (
    <div className="flex max-w-6xl flex-col gap-5">
      <div>
        <h1 className="text-2xl font-bold">{t("manageHolds")}</h1>
        <p className="text-muted">{t("manageHoldsOnly")}</p>
      </div>
      <Panel title={t("manageHoldsAll")}>
        {!holds.data ? (
          <Waiting part error={holds.error} retry={holds.refetch} own={errors} />
        ) : holds.data.length === 0 ? (
          <p className="text-muted">{t("manageHoldsNone")}</p>
        ) : (
          <Holds holds={holds.data} />
        )}
      </Panel>
      <div className="grid items-start gap-5 xl:grid-cols-[1fr_22rem]">
        {own ? (
          <RulesForm key={own.map((rule) => rule.id).join()} rules={own} timeZone={config?.timeZone ?? "Asia/Colombo"} />
        ) : (
          <Waiting part error={rules.error} retry={rules.refetch} own={errors} />
        )}
        <div className="flex flex-col gap-5">
          <Panel title={t("managePrice")}>
            <Facts
              rows={[
                [t("manageMore"), t("manageMorePays")],
                [t("manageLess"), t("manageLessBack")],
              ]}
            />
            <p className="text-sm text-muted">{t("managePriceBoth")}</p>
          </Panel>
          <Panel title={t("manageTokens")}>
            <p className="text-muted">{t("manageTokensHelp")}</p>
          </Panel>
        </div>
      </div>
    </div>
  );
}

function Holds({ holds }: { holds: DeskHold[] }) {
  const { t } = useTranslation();
  const { dayOf, dayTime } = useDates();
  const money = useMoney();
  const { name } = usePlaceName();
  return (
    <MoveTable
      head={["manageToken", "ticketPassenger", "manageFirstTrip", "holdSeats", "holdValue", "holdUntil", "holdStatus"]}
      rows={holds.map(({ hold, passenger }) => {
        const [text, tone] = holdStates[hold.status];
        return {
          key: hold.token,
          cells: [
            <Link key="open" to={`/bookings/${hold.booking.reference}`} className="inline-flex min-h-11 items-center font-semibold whitespace-nowrap text-blue-dark underline">
              {hold.token}
            </Link>,
            passenger.fullName ?? t("manageNoName"),
            <span key="trip">
              <span className="block">{dayTime(hold.firstDeparture)}</span>
              <span className="block text-muted">{`${name(hold.from)} → ${name(hold.to)}`}</span>
            </span>,
            String(hold.seats),
            <span key="value" className="whitespace-nowrap">
              {money(hold.value)}
            </span>,
            dayOf(hold.validUntil),
            <Pill key="state" tone={tone}>
              {t(text)}
            </Pill>,
          ],
        };
      })}
    />
  );
}

const ranges = { moveUntilHours: [0, 168], holdUntilHours: [0, 168], tokenMonths: [1, 36] } as const;
type NumberField = keyof typeof ranges;

function RulesForm({ rules, timeZone }: { rules: Rule[]; timeZone: string }) {
  const { t } = useTranslation();
  const now = rules.find((rule) => rule.status === "CURRENT")?.value;
  const [hold, setHold] = useState(now?.holdAllowed === true);
  const [move, setMove] = useState(now?.moveAllowed === true);
  const [numbers, setNumbers] = useState<Record<NumberField, string>>({
    moveUntilHours: String(now?.moveUntilHours ?? ""),
    holdUntilHours: String(now?.holdUntilHours ?? ""),
    tokenMonths: String(now?.tokenMonths ?? ""),
  });
  const [startsOn, setStartsOn] = useState(() => dateIn(timeZone, Date.now()));
  const [reason, setReason] = useState("");
  const save = useChangeRules();
  const wrong = (name: NumberField) => !/^\d+$/.test(numbers[name].trim()) || Number(numbers[name]) < ranges[name][0] || Number(numbers[name]) > ranges[name][1];
  const number = (name: NumberField, label: string) => (
    <Field
      label={label}
      inputMode="numeric"
      value={numbers[name]}
      onChange={(event) => setNumbers({ ...numbers, [name]: event.target.value })}
      error={wrong(name) ? t("errorNumber") : undefined}
    />
  );
  const toggle = (label: string, on: boolean, set: (on: boolean) => void) => (
    <label className="flex min-h-11 items-center gap-3 font-medium">
      <input type="checkbox" role="switch" className="size-5 shrink-0 accent-blue" checked={on} onChange={(event) => set(event.target.checked)} />
      {label}
    </label>
  );
  return (
    <Card className="p-5">
      <form
        noValidate
        className="flex flex-col gap-4"
        onSubmit={(event) => {
          event.preventDefault();
          const value = {
            moveAllowed: move,
            moveUntilHours: Number(numbers.moveUntilHours),
            holdAllowed: hold,
            holdUntilHours: Number(numbers.holdUntilHours),
            tokenMonths: Number(numbers.tokenMonths),
          };
          save.mutate({ scope: "EVERYONE", startsOn, changes: [{ key: "PASSENGER_CHANGES", value }], ...(reason.trim() ? { reason: reason.trim() } : {}) });
        }}
      >
        <h2 className="text-lg font-bold">{t("manageRules")}</h2>
        {rules.some((rule) => rule.status === "PLANNED") && <p className="text-muted">{t("rulesPlanned")}</p>}
        {toggle(t("manageRuleHold"), hold, setHold)}
        {number("holdUntilHours", t("manageRuleHoldEnds"))}
        {number("tokenMonths", t("manageRuleMonths"))}
        {toggle(t("manageRuleMove"), move, setMove)}
        {number("moveUntilHours", t("manageRuleMoveEnds"))}
        <Field label={t("rulesStart")} type="date" min={dateIn(timeZone, Date.now())} value={startsOn} onChange={(event) => setStartsOn(event.target.value)} />
        <Field label={t("rulesReason")} maxLength={300} value={reason} onChange={(event) => setReason(event.target.value)} />
        <p className="text-sm text-muted">{t("manageRuleNote")}</p>
        <Failure error={save.error} own={{ RULE_IN_THE_PAST: "errorPast", RULE_VALUE_INVALID: "errorNumber" }} />
        <div className="flex flex-wrap gap-3">
          <Button type="submit" disabled={(Object.keys(ranges) as NumberField[]).some(wrong) || !startsOn || save.isPending}>
            {t("rulesSave")}
          </Button>
          <Button asChild variant="outline">
            <Link to="/business-rules/history">{t("rulesSeeAll")}</Link>
          </Button>
        </div>
      </form>
    </Card>
  );
}
