import type { components } from "@marketplace/api-client";
import { Button, Facts, Panel, Pill } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { api, MoveTable, useDates, useMoney, usePlaceName, Waiting } from "@marketplace/web-core";
import { useQuery } from "@tanstack/react-query";
import { useTranslation } from "react-i18next";
import { Link, useParams } from "react-router";

type TripMoney = components["schemas"]["TripMoney"];

const errors = { FORBIDDEN: "errorAdminOnly", TRIP_NOT_FOUND: "notFoundTitle" } as const;

const states = {
  NOTHING: ["payNothing", "plain"],
  WAITS: ["tripMoneyWaits", "wait"],
  IN_STATEMENT: ["tripMoneyInPayout", "good"],
} as const satisfies Record<TripMoney["companies"][number]["state"], readonly [MessageKey, "good" | "wait" | "plain"]>;

/** In whole cents, so that the check is exact. */
export function shared({ companies, commission, differences, held }: Pick<TripMoney, "companies" | "commission" | "differences" | "held">) {
  const cents = (value: number) => Math.round(value * 100);
  const parts = [commission, differences, held, ...companies.flatMap((company) => [company.toBank, company.cash])];
  return parts.reduce((sum, value) => sum + cents(value), 0) / 100;
}

/** Who gets what from one trip, also after its passengers were moved. */
export function TripMoneyPage() {
  const { id = "" } = useParams();
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const { name } = usePlaceName();
  const money = useMoney();
  const { data, error, refetch } = useQuery({
    queryKey: ["trips", id, "money"],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/admin/trips/{id}/money", { params: { path: { id } }, signal })).data,
    retry: false,
  });
  if (!data) return <Waiting error={error} retry={refetch} own={errors} />;
  const total = shared(data);
  const matches = total === data.customers;
  return (
    <div className="flex max-w-6xl flex-col gap-5">
      <div className="flex flex-col gap-1">
        <h1 className="text-2xl font-bold">{t("tripMoneyTitle")}</h1>
        <p className="font-semibold">{`${name(data.from)} – ${name(data.to)}, ${dayTime(data.departsAt)}`}</p>
        {data.moved > 0 && <p className="text-muted">{t("tripMoneyMoved", { count: data.moved })}</p>}
      </div>
      <Panel title={t("tripMoneyCompanies")}>
        {data.companies.length === 0 ? (
          <p className="text-muted">{t("tripMoneyNone")}</p>
        ) : (
          <MoveTable
            head={["payoutCompany", "movePaid", "tripMoneyCommission", "tripMoneyMovedCustomers", "payoutCash", "payoutToBank", "refundsState"]}
            rows={data.companies.map((company) => {
              const [label, tone] = states[company.state];
              return {
                key: company.company,
                cells: [
                  company.company,
                  money(company.customers),
                  money(company.commission),
                  money(company.moved),
                  money(company.cash),
                  <strong key="bank">{money(company.toBank)}</strong>,
                  <Pill key="state" tone={tone}>
                    {t(label)}
                  </Pill>,
                ],
              };
            })}
          />
        )}
      </Panel>
      <div className="grid items-start gap-5 md:grid-cols-2">
        <Panel title={t("moneyPlatform")}>
          <Facts
            rows={[
              [t("tripMoneyCommission"), money(data.commission)],
              [t("tripMoneyDifferences"), money(data.differences)],
              [t("tripMoneyKeeps"), money(data.commission + data.differences)],
              [t("tripMoneyHeld"), data.held === 0 ? undefined : money(data.held)],
            ]}
          />
        </Panel>
        <Panel title={t("tripMoneyCheck")}>
          <Facts
            rows={[
              [t("movePaid"), money(data.customers)],
              [t("tripMoneyBoth"), money(total)],
            ]}
          />
          <p>
            <Pill tone={matches ? "good" : "bad"}>{t(matches ? "tripMoneyMatches" : "tripMoneyWrong")}</Pill>
          </p>
          <Button variant="outline" asChild className="self-start">
            <Link to="/price-differences">{t("tripMoneyDifferences")}</Link>
          </Button>
        </Panel>
      </div>
    </div>
  );
}
