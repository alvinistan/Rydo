import { Button, Card, cn, MessagePage } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { errorText, useConfig } from "@marketplace/web-core";
import { useTranslation } from "react-i18next";
import { Link, useSearchParams } from "react-router";
import { useRemoveRule, useRules } from "./api";
import { canEnd, describe, products, type Rule, ruleNames, type Translate } from "./rules";

const statuses = {
  CURRENT: "ruleCurrent",
  PLANNED: "rulePlanned",
  ENDED: "ruleEnded",
} as const satisfies Record<Rule["status"], MessageKey>;
const colours = { CURRENT: "text-green-text", PLANNED: "text-orange-text", ENDED: "text-muted" };
const columns = ["columnRule", "columnValue", "columnFor", "columnFrom", "columnStatus", "columnBy"] as const;

export function RulesHistoryPage() {
  const { t, i18n } = useTranslation();
  const [address] = useSearchParams();
  const company = address.get("company");
  const { data, error, refetch } = useRules();
  const { data: config } = useConfig();
  const remove = useRemoveRule();
  if (error) {
    return (
      <MessagePage title={t("errorTitle")}>
        <p className="text-muted">{t(errorText(error))}</p>
        <Button onClick={() => void refetch()}>{t("tryAgain")}</Button>
      </MessagePage>
    );
  }
  if (!data) return <MessagePage title={t("loading")} />;

  const rules = company ? data.filter((rule) => rule.ownerId === company) : data;
  const name = rules[0]?.ownerName;
  const date = new Intl.DateTimeFormat(i18n.language, { dateStyle: "medium", timeZone: config?.timeZone ?? "Asia/Colombo" });
  const cell = "border-b border-line px-4 py-3 text-left align-middle";
  return (
    <div className="flex flex-col gap-5">
      <h1 className="text-2xl font-bold">{company && name ? t("rulesFor", { company: name }) : t("rulesHistory")}</h1>
      <Link to={`/business-rules${company ? `?company=${company}` : ""}`} className="flex min-h-11 items-center text-blue-dark underline">
        {t("rulesBack")}
      </Link>
      {remove.error && (
        <p role="alert" className="font-medium text-danger">
          {t(errorText(remove.error))}
        </p>
      )}
      {rules.length === 0 && <p>{t("rulesForNone")}</p>}
      <Card tabIndex={0} className="relative overflow-x-auto p-0">
        <table className="w-full min-w-4xl border-collapse">
          <thead className="bg-canvas text-sm text-muted">
            <tr>
              {columns.map((column) => (
                <th key={column} scope="col" className={cn(cell, "font-semibold")}>
                  {t(column)}
                </th>
              ))}
              <td className={cell} />
            </tr>
          </thead>
          <tbody>
            {rules.map((rule) => {
              const name = t(ruleNames[rule.key] ?? "columnRule");
              const removable = rule.status === "PLANNED" ? "ruleCancelPlan" : canEnd(rule) ? "ruleEndNow" : undefined;
              return (
                <tr key={rule.id}>
                  <td className={cn(cell, "font-semibold")}>{name}</td>
                  <td className={cell}>{describe(rule.key, rule.value, t as unknown as Translate, i18n.language)}</td>
                  <td className={cell}>
                    {rule.ownerId && (
                      <Link to={`/business-rules?company=${rule.ownerId}`} className="flex min-h-11 items-center font-semibold text-blue-dark underline">
                        {rule.ownerName}
                      </Link>
                    )}
                    {t(rule.productType ? (products[rule.productType] ?? "scopeEveryone") : "scopeEveryone")}
                  </td>
                  <td className={cell}>{date.format(new Date(rule.startsAt))}</td>
                  <td className={cn(cell, "font-semibold", colours[rule.status])}>{t(statuses[rule.status])}</td>
                  <td className={cell}>{rule.changedBy ?? t("ruleStartValue")}</td>
                  <td className={cn(cell, "text-right")}>
                    {removable && (
                      <button
                        type="button"
                        disabled={remove.isPending}
                        aria-label={`${t(removable)}: ${name}`}
                        onClick={() => remove.mutate(rule.id)}
                        className="min-h-11 cursor-pointer px-2 font-medium text-blue-dark underline"
                      >
                        {t(removable)}
                      </button>
                    )}
                  </td>
                </tr>
              );
            })}
          </tbody>
        </table>
      </Card>
    </div>
  );
}
