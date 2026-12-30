import type { components } from "@marketplace/api-client";
import { Button, Panel, Pill, type PillTone } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { api, Failure, Field, MoveTable, useDates, useMoney, Waiting } from "@marketplace/web-core";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { useState } from "react";
import { useTranslation } from "react-i18next";
import { Link } from "react-router";

type Difference = components["schemas"]["PriceDifference"];

const errors = { FORBIDDEN: "errorAdminOnly", NOTHING_TO_DECIDE: "errorDiffDecided", BOOKING_NOT_FOUND: "notFoundTitle" } as const;

/** Who gets what is left, or why nobody has it yet. */
export function goesTo(one: Difference): [MessageKey, PillTone] {
  if (one.state === "NOTHING_LEFT") return ["diffNothing", "plain"];
  if (one.state === "TRIP_NOT_FINISHED") return ["diffWaits", "wait"];
  if (one.state === "DECISION_NEEDED") return ["diffDecide", "wait"];
  if (!one.firstCompanyGets) return ["diffPlatform", "good"];
  return [one.platformGets ? "diffShared" : "diffFirst", "good"];
}

export function DifferencesPage() {
  const { t } = useTranslation();
  const money = useMoney();
  const { data, error, refetch } = useQuery({
    queryKey: ["price-differences"],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/admin/price-differences", { signal })).data ?? [],
    refetchInterval: 60_000,
    retry: false,
  });
  if (!data) return <Waiting error={error} retry={refetch} own={errors} />;
  const open = data.filter((one) => one.state === "DECISION_NEEDED");
  return (
    <div className="flex max-w-6xl flex-col gap-5">
      <h1 className="text-2xl font-bold">{t("diffTitle")}</h1>
      {open.length > 0 && (
        <Panel title={t("diffDecideTitle")}>
          <p className="text-muted">{t("diffDecideHelp")}</p>
          <ul className="flex flex-col divide-y divide-line">
            {open.map((one) => (
              <li key={one.bookingId} className="py-4 first:pt-0 last:pb-0">
                <Decide one={one} />
              </li>
            ))}
          </ul>
        </Panel>
      )}
      <Panel title={t("diffPanel")}>
        {data.length === 0 ? (
          <p className="text-muted">{t("diffNone")}</p>
        ) : (
          <MoveTable
            head={["moveBooking", "diffMoved", "moveLeft", "diffPrice", "diffGets", "moveDifference", "diffGoes", "movePlatform"]}
            rows={data.map((one) => {
              const [text, tone] = goesTo(one);
              return {
                key: one.bookingId,
                cells: [
                  <Link key="link" to={`/bookings/${one.reference}/money`} className="inline-flex min-h-11 items-center font-semibold text-blue-dark underline">
                    {one.reference}
                  </Link>,
                  `${one.firstCompany} → ${one.newCompany}`,
                  money(one.afterCommission),
                  money(one.newCompanyPrice),
                  money(one.newCompanyGets),
                  <strong key="difference">{money(one.difference)}</strong>,
                  <Pill key="to" tone={tone}>
                    {t(text)}
                  </Pill>,
                  money(one.platformInTotal),
                ],
              };
            })}
          />
        )}
      </Panel>
      <p className="text-muted">
        {t("diffPolicyHelp")}{" "}
        <Link to="/business-rules" className="inline-flex min-h-11 items-center font-semibold text-blue-dark underline">
          {t("diffPolicy")}
        </Link>
      </p>
    </div>
  );
}

function Decide({ one }: { one: Difference }) {
  const { t } = useTranslation();
  const money = useMoney();
  const { dayTime } = useDates();
  const queries = useQueryClient();
  const [reason, setReason] = useState("");
  const decide = useMutation({
    mutationFn: (platformPercent: number) =>
      api.POST("/api/v1/admin/price-differences/{bookingId}/decision", { params: { path: { bookingId: one.bookingId } }, body: { platformPercent, reason: reason.trim() } }),
    onSettled: () => queries.invalidateQueries({ queryKey: ["price-differences"] }),
  });
  const choices = [
    [100, "diffPlatform"],
    [0, "diffFirst"],
    [50, "diffEqually"],
  ] as const;
  return (
    <div className="flex flex-col gap-3">
      <p className="font-semibold">{`${one.reference}: ${money(one.difference)}`}</p>
      <p className="text-sm text-muted">{`${one.firstCompany} → ${one.newCompany} · ${dayTime(one.movedAt)}`}</p>
      <Field label={t("diffReason")} maxLength={300} value={reason} onChange={(e) => setReason(e.target.value)} />
      <Failure error={decide.error} own={errors} />
      <div className="flex flex-wrap gap-3">
        {choices.map(([percent, label]) => (
          <Button key={percent} variant={percent === 100 ? "primary" : "outline"} disabled={!reason.trim() || decide.isPending} onClick={() => decide.mutate(percent)}>
            {t(label)}
          </Button>
        ))}
      </div>
    </div>
  );
}
