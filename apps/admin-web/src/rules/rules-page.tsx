import { Button, Card, MessagePage, Status } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { errorText, Field, useConfig } from "@marketplace/web-core";
import { type ReactNode, useState } from "react";
import { useTranslation } from "react-i18next";
import { Link, useSearchParams } from "react-router";
import { useItems } from "../checks/api";
import { useChangeRules, useRules } from "./api";
import {
  allowed, changedRules, currentValues, describe, frequencies, invalidFields, type Rule, type RuleForm, ruleNames, type Scope, scopes, toForm,
  type RefundStep, weekdayName,
  type Translate,
} from "./rules";

const errors = { RULE_IN_THE_PAST: "errorPast", RULE_VALUE_INVALID: "errorNumber", RULE_NO_TIME_TO_ANSWER: "errorAnswerTime" } as const;

export function RulesPage() {
  const { t } = useTranslation();
  const { data, error, refetch } = useRules();
  const { data: config } = useConfig();
  const [address] = useSearchParams();
  const company = address.get("company") ?? undefined;
  const companies = useItems("companies");
  const name = companies.data?.find((item) => item.id === company)?.title ?? data?.find((rule) => rule.ownerId === company)?.ownerName;
  if (company && companies.isPending) return <MessagePage title={t("loading")} />;
  if (error) {
    return (
      <MessagePage title={t("errorTitle")}>
        <p className="text-muted">{t(errorText(error))}</p>
        <Button onClick={() => void refetch()}>{t("tryAgain")}</Button>
      </MessagePage>
    );
  }
  if (!data) return <MessagePage title={t("loading")} />;
  if (company && !name) return <MessagePage title={t("notFoundTitle")} />;
  return <RulesForm key={company} company={company && name ? { id: company, name } : undefined}
      companies={(companies.data ?? []).filter((item) => item.status === "VERIFIED").map(({ id, title }) => ({ id, name: title }))}
      rules={data} timeZone={config?.timeZone ?? "Asia/Colombo"} />;
}

/** The date in the marketplace's time zone, whatever the computer is set to. */
export const dateIn = (timeZone: string, moment: number) => new Intl.DateTimeFormat("sv", { timeZone }).format(moment);

interface Company {
  id: string;
  name: string;
}

function RulesForm({ rules, timeZone, company, companies }: { rules: Rule[]; timeZone: string; company: Company | undefined; companies: Company[] }) {
  const { t, i18n } = useTranslation();
  const [address, setAddress] = useSearchParams();
  const asked = address.get("for") ?? "";
  const scope: Scope = asked in scopes ? (asked as Scope) : "EVERYONE";
  const before = toForm(currentValues(rules, scope, company?.id));
  const [edits, setEdits] = useState<Partial<RuleForm>>({});
  const [startsOn, setStartsOn] = useState(() => dateIn(timeZone, Date.now() + 86_400_000));
  const [reason, setReason] = useState("");
  const save = useChangeRules();

  const form = { ...before, ...edits };
  const changes = changedRules(before, form, scope);
  const invalid = invalidFields(form, scope);
  const set = (part: Partial<RuleForm>) => {
    save.reset();
    setEdits({ ...edits, ...part });
  };

  const number = (name: keyof RuleForm, label: MessageKey) => (
    <Field
      label={t(label)}
      inputMode="decimal"
      value={String(form[name])}
      onChange={(e) => set({ [name]: e.target.value })}
      error={invalid.includes(name) ? t(name === "answerHours" && Number(form.answerHours) >= Number(form.transferHours) ? "errorAnswerTime" : "errorNumber") : undefined}
    />
  );
  const tick = (name: keyof RuleForm, label: MessageKey) => (
    <label className="flex min-h-11 items-center gap-3 font-medium">
      <input type="checkbox" className="size-5 accent-blue" checked={form[name] === true} onChange={(e) => set({ [name]: e.target.checked })} />
      {t(label)}
    </label>
  );
  const choice = (name: keyof RuleForm, label: MessageKey, options: [string, string][]) => (
    <Field label={t(label)}>
      {(props) => (
        <select {...props} value={String(form[name])} onChange={(e) => set({ [name]: e.target.value })}>
          {options.map(([value, text]) => (
            <option key={value} value={value}>
              {text}
            </option>
          ))}
        </select>
      )}
    </Field>
  );
  const shares: [string, string][] = [
    ["100", t("rulePlatformGets")],
    ["0", t("ruleFirstGets")],
    ["50", t("ruleShared")],
    ["EACH_TIME", t("ruleEachTime")],
  ];
  if (!shares.some(([value]) => value === form.difference)) {
    const platform = form.difference;
    shares.push([platform, t("ruleSharedOther", { platform, first: String(100 - Number(platform)) })]);
  }

  return (
    <div className="flex flex-col gap-5">
      <div className="flex flex-wrap items-center gap-x-6">
        <h1 className="text-2xl font-bold">{company ? t("rulesFor", { company: company.name }) : t("rules")}</h1>
        <div aria-live="polite">{save.isSuccess && <Status tone="success">{t("saved")}</Status>}</div>
      </div>
      {company && (
        <div className="flex flex-wrap items-center gap-x-6">
          <p className="text-muted">{t("rulesForHelp")}</p>
          <Link to={`/companies/${company.id}`} className="flex min-h-11 items-center text-blue-dark underline">
            {t("rulesForBack")}
          </Link>
        </div>
      )}
      {rules.some((rule) => rule.ownerId === company?.id && rule.status === "PLANNED") && <p className="text-muted">{t("rulesPlanned")}</p>}
      <form
        noValidate
        onSubmit={(event) => {
          event.preventDefault();
          save.mutate(
            { scope, startsOn, changes, ...(company ? { ownerId: company.id } : {}), ...(reason.trim() ? { reason: reason.trim() } : {}) },
            {
              onSuccess: () => {
                setEdits({});
                setReason("");
              },
            },
          );
        }}
        className="grid items-start gap-5 xl:grid-cols-[1fr_22rem]"
      >
        <div className="gap-5 md:columns-2 *:mb-5 *:break-inside-avoid">
          <Part title="ruleCommission">{number("percent", "ruleCommissionField")}</Part>
          <Part title="ruleCancelling">
            <RefundSteps steps={form.steps} wrong={invalid.includes("steps")} onChange={(steps) => set({ steps })} />
          </Part>
          {allowed("PAYOUT", scope) && (
            <Part title={scope === "CAR_SHARING" ? "ruleOwnerPayout" : "rulePayout"}>
              {choice("frequency", "ruleFrequency", Object.entries(frequencies).map(([value, label]) => [value, t(label)]))}
              {(form.frequency === "WEEKLY" || form.frequency === "FORTNIGHTLY") &&
                choice("weekday", "ruleWeekday", [1, 2, 3, 4, 5, 6, 7].map((day) => [String(day), weekdayName(day, i18n.language)]))}
              {form.frequency === "MONTHLY" && number("dayOfMonth", "ruleDayOfMonth")}
              {number("minimumAmount", "ruleMinimum")}
              {number("hoursAfterTrip", "ruleWait")}
              {choice("automatic", "ruleWhoStarts", [["true", t("ruleAutomatic")], ["false", t("ruleApproved")]])}
            </Part>
          )}
          {allowed("CASH_PAYMENT", scope) && (
            <Part title="ruleCash">
              {tick("cash", "ruleCashField")}
              <p className="text-sm text-muted">{t("ruleCashNote")}</p>
            </Part>
          )}
          {scope === "CAR_SHARING" && (
            <>
              <Part title="ruleSeatPrice">
                <p className="text-sm text-muted">{t("ruleSeatPriceNote")}</p>
                {number("lowestPrice", "ruleLowestPrice")}
                {number("highestPrice", "ruleHighestPrice")}
              </Part>
              <Part title="ruleFee">{number("passengerFee", "ruleFeeField")}</Part>
              <Part title="ruleHold">{number("holdMinutes", "ruleHoldField")}</Part>
              <Part title="ruleDetour">{number("detour", "ruleDetourField")}</Part>
            </>
          )}
          {allowed("TRANSFER_DEADLINE", scope) && (
            <>
              <Part title="ruleDeadline">{number("transferHours", "ruleDeadlineField")}</Part>
              <Part title="ruleRefusal">
                {tick("canRefuse", "ruleCanRefuse")}
                {tick("offerOther", "ruleOfferOther")}
                {number("refusalRefund", "ruleRefusalRefund")}
                {number("answerHours", "ruleAnswerHours")}
                {choice("withoutAnswer", "ruleNoAnswer", [["ACCEPT", t("ruleTravels")], ["REFUND", t("ruleRefunded")]])}
              </Part>
              <Part title="ruleDifference">
                {choice("difference", "ruleDifferenceField", shares)}
                <p className="text-sm text-green-text">{t("ruleAlwaysOn")}</p>
              </Part>
            </>
          )}
        </div>
        <Part title="rulesYourChanges">
          {changes.length === 0 && <p className="text-muted">{t("rulesNoChanges")}</p>}
          {changes.length > 0 && (
            <dl data-testid="changes" className="flex flex-col gap-3">
              {changes.map(({ key, value }) => (
                <div key={key} className="border-b border-line pb-3">
                  <dt className="text-sm text-muted">{t(ruleNames[key] ?? "columnRule")}</dt>
                  <dd className="font-bold">{describe(key, value, t as unknown as Translate, i18n.language)}</dd>
                </div>
              ))}
            </dl>
          )}
          <Field label={t("rulesCompany")}>
            {(props) => (
              <select
                {...props}
                value={company?.id ?? ""}
                onChange={(e) => setAddress({ ...(e.target.value ? { company: e.target.value } : {}), ...(scope === "EVERYONE" ? {} : { for: scope }) })}
              >
                <option value="">{t("rulesAllCompanies")}</option>
                {[...(company && !companies.some(({ id }) => id === company.id) ? [company] : []), ...companies].map(({ id, name }) => (
                  <option key={id} value={id}>
                    {name}
                  </option>
                ))}
              </select>
            )}
          </Field>
          <Field label={t("rulesScope")}>
            {(props) => (
              <select
                {...props}
                value={scope}
                onChange={(e) => {
                  save.reset();
                  setEdits({});
                  setAddress({ ...(company ? { company: company.id } : {}), ...(e.target.value === "EVERYONE" ? {} : { for: e.target.value }) });
                }}
              >
                {Object.entries(scopes).map(([value, label]) => (
                  <option key={value} value={value}>
                    {t(label)}
                  </option>
                ))}
              </select>
            )}
          </Field>
          <Field label={t("rulesStart")} type="date" min={dateIn(timeZone, Date.now())} value={startsOn} onChange={(e) => setStartsOn(e.target.value)} />
          <p className="text-sm text-muted">{t("rulesStartNote")}</p>
          <Field label={t("rulesReason")} maxLength={300} value={reason} onChange={(e) => setReason(e.target.value)} />
          {save.error && (
            <p role="alert" className="font-medium text-danger">
              {t(errorText(save.error, errors))}
            </p>
          )}
          <Button type="submit" disabled={changes.length === 0 || invalid.length > 0 || !startsOn || save.isPending}>
            {t("rulesSave")}
          </Button>
          <Button asChild variant="outline">
            <Link to={`/business-rules/history${company ? `?company=${company.id}` : ""}`}>{t("rulesSeeAll")}</Link>
          </Button>
        </Part>
      </form>
    </div>
  );
}

/** How much comes back, from early to late. The last step counts until the departure. */
function RefundSteps({ steps, wrong, onChange }: { steps: RefundStep[]; wrong: boolean; onChange: (steps: RefundStep[]) => void }) {
  const { t } = useTranslation();
  const change = (index: number, part: Partial<RefundStep>) => onChange(steps.map((step, i) => (i === index ? { ...step, ...part } : step)));
  const last = steps.length - 1;
  return (
    <>
      <p className="text-sm text-muted">{t("ruleStepNote")}</p>
      {steps.map((step, i) =>
        i === last ? (
          <Field key="last" label={t("ruleStepLast")} inputMode="decimal" value={step.percent} onChange={(e) => change(i, { percent: e.target.value })} />
        ) : (
          <div key={i} className="grid grid-cols-2 items-end gap-3 border-b border-line pb-4">
            <Field label={t("ruleStepHours")} inputMode="numeric" value={step.hours} onChange={(e) => change(i, { hours: e.target.value })} />
            <Field label={t("ruleStepPercent")} inputMode="decimal" value={step.percent} onChange={(e) => change(i, { percent: e.target.value })} />
            <Button variant="outline" className="col-span-2 justify-self-start" onClick={() => onChange(steps.filter((_, other) => other !== i))}>
              {t("ruleStepRemove", { number: i + 1 })}
            </Button>
          </div>
        ),
      )}
      {wrong && (
        <p role="alert" className="text-sm text-danger">
          {t("errorSteps")}
        </p>
      )}
      {steps.length < 10 && (
        <Button variant="outline" className="self-start" onClick={() => onChange([...steps.slice(0, last), { hours: "", percent: "" }, ...steps.slice(last)])}>
          {t("ruleStepAdd")}
        </Button>
      )}
    </>
  );
}

export function Part({ title, children }: { title: MessageKey; children: ReactNode }) {
  const { t } = useTranslation();
  return (
    <Card className="flex flex-col gap-4 p-5">
      <h2 className="text-lg font-bold">{t(title)}</h2>
      {children}
    </Card>
  );
}
