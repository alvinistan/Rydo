import type { components } from "@marketplace/api-client";
import { cn, Panel, Pill } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { api, MoveTable, useDates, useMoney, Waiting } from "@marketplace/web-core";
import { useQuery } from "@tanstack/react-query";
import { useTranslation } from "react-i18next";
import { useParams } from "react-router";

type Line = components["schemas"]["MoneyLine"];

const errors = { FORBIDDEN: "errorAdminOnly", BOOKING_NOT_FOUND: "errorMoneyNone" } as const;

const steps = {
  BOOKING: "moneyBooked",
  TRANSFER_OUT: "moneyOut",
  TRANSFER_IN: "moneyIn",
  DIFFERENCE: "moneyDifference",
  DIFFERENCE_SHARE: "moneyShare",
  REFUND: "moneyRefund",
  COMPLAINT: "moneyComplaint",
} as const satisfies Record<Line["entry"], MessageKey>;

/** Every step of the money of one booking. The parts add up to what the passenger pays. */
export function MoneyPage() {
  const { t, i18n } = useTranslation();
  const { dayTime } = useDates();
  const money = useMoney();
  const { reference = "" } = useParams();
  const { data, error, refetch } = useQuery({
    queryKey: ["money", reference],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/admin/bookings/{reference}/money", { params: { path: { reference } }, signal })).data,
    retry: false,
  });
  if (!data) return <Waiting error={error} retry={refetch} own={errors} />;
  const number = new Intl.NumberFormat(i18n.language, { maximumFractionDigits: 2 });
  const change = new Intl.NumberFormat(i18n.language, { maximumFractionDigits: 2, signDisplay: "always" });
  const show = (value: number) => (value === 0 ? "" : change.format(value));
  const cell = "border-b border-line px-3 py-3 align-top";
  const amount = cn(cell, "text-right whitespace-nowrap");
  const head = cn(cell, "font-semibold");
  return (
    <div className="flex max-w-6xl flex-col gap-5">
      <h1 className="text-2xl font-bold">{t("moneyTitle", { reference: data.reference })}</h1>
      <p className="rounded-xl bg-green/10 p-4 font-semibold text-green-text">{t("moneyAddsUp", { amount: money(data.customer) })}</p>
      <Panel title={t("moneySteps")}>
        <div className="relative overflow-x-auto">
          <table className="w-full min-w-3xl border-collapse text-left">
            <thead className="bg-canvas text-sm text-muted">
              <tr>
                <th className={head}>{t("moneyWhen")}</th>
                <th className={head}>{t("moneyWhat")}</th>
                <th className={cn(head, "text-right")}>{t("moneyPlatform")}</th>
                {data.companies.map((one) => (
                  <th key={one.company} className={cn(head, "text-right")}>
                    {one.company}
                  </th>
                ))}
                <th className={cn(head, "text-right")}>{t("moveDifference")}</th>
              </tr>
            </thead>
            <tbody>
              {data.lines.map((line) => (
                <tr key={line.id}>
                  <td className={cell}>{dayTime(line.at)}</td>
                  <td className={cell}>{t(steps[line.entry], { company: line.company ?? t("moneyPlatform") })}</td>
                  <td className={amount}>{show(line.commission + line.platform)}</td>
                  {data.companies.map((one) => (
                    <td key={one.company} className={amount}>
                      {one.company === line.company && show(line.companyEarns)}
                    </td>
                  ))}
                  <td className={amount}>{show(line.held)}</td>
                </tr>
              ))}
              <tr className="font-bold">
                <td className={cell}>{t("moneyFinal")}</td>
                <td className={cell} />
                <td className={amount}>{number.format(data.commission + data.platformDifference)}</td>
                {data.companies.map((one) => (
                  <td key={one.company} className={amount}>
                    {number.format(one.earns)}
                  </td>
                ))}
                <td className={amount}>{number.format(data.held)}</td>
              </tr>
            </tbody>
          </table>
        </div>
        <p className="text-sm text-muted">{t("moneyFixed")}</p>
      </Panel>
      <Payments reference={data.reference} />
    </div>
  );
}

const payments = {
  INITIATED: ["paymentStarted", "plain"],
  PENDING: ["paymentStarted", "plain"],
  SUCCESS: ["paymentPaid", "good"],
  FAILED: ["paymentFailed", "bad"],
  EXPIRED: ["paymentExpired", "plain"],
  REFUND_PENDING: ["paymentRefunding", "wait"],
  PARTIALLY_REFUNDED: ["paymentPartly", "plain"],
  REFUNDED: ["paymentRefunded", "plain"],
} as const satisfies Record<components["schemas"]["BookingPayment"]["status"], readonly [MessageKey, "good" | "bad" | "wait" | "plain"]>;

/** What the passenger paid online, and when that money reached the bank. */
function Payments({ reference }: { reference: string }) {
  const { t } = useTranslation();
  const { day, dayTime } = useDates();
  const money = useMoney();
  const { data, error, refetch } = useQuery({
    queryKey: ["payments", reference],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/admin/bookings/{reference}/payments", { params: { path: { reference } }, signal })).data,
    retry: false,
  });
  if (!data) return <Waiting error={error} retry={refetch} own={errors} part />;
  return (
    <Panel title={t("paymentsOnline")}>
      {data.length === 0 ? (
        <p className="text-muted">{t("paymentsNone")}</p>
      ) : (
        <>
          <MoveTable
            head={["moneyWhen", "paymentsAmount", "refundsState", "paymentsNumber", "depositFeeShort", "paymentsBank"]}
            rows={data.map((payment) => {
              const [label, tone] = payments[payment.status];
              return {
                key: payment.id,
                cells: [
                  dayTime(payment.createdAt),
                  <span key="amount" className="flex flex-col">
                    <strong>{money(payment.amount)}</strong>
                    {payment.extraCharge && <span className="text-sm text-muted">{t("paymentsExtra")}</span>}
                  </span>,
                  <span key="state" className="flex flex-wrap gap-2">
                    <Pill tone={tone}>{t(label)}</Pill>
                    {payment.test && <Pill tone="wait">{t("refundsTest")}</Pill>}
                  </span>,
                  <span key="number" className="wrap-anywhere">
                    {payment.reference}
                  </span>,
                  payment.fee === undefined ? "" : money(payment.fee),
                  payment.depositedOn ? `${day(payment.depositedOn)}, ${payment.depositReference}` : "",
                ],
              };
            })}
          />
          <p className="text-sm text-muted">{t("paymentsFeeHelp")}</p>
        </>
      )}
    </Panel>
  );
}
