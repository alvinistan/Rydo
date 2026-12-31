import type { components } from "@marketplace/api-client";
import { Button, Panel, Pill } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { api, Failure, Field, MoveTable, useDates, useMoney, Waiting } from "@marketplace/web-core";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { useState } from "react";
import { useTranslation } from "react-i18next";
import { Link } from "react-router";
import { bookingPath } from "./booking-path";

type WaitingPayment = components["schemas"]["WaitingPayment"];

const errors = {
  FORBIDDEN: "errorAdminOnly",
  DEPOSIT_DOES_NOT_ADD_UP: "errorDepositSum",
  DEPOSIT_KNOWN: "errorDepositKnown",
  DEPOSIT_PAYMENTS_CHANGED: "errorDepositChanged",
} as const satisfies Record<string, MessageKey>;

/** Whole cents, so that sums stay exact. Undefined for anything that is not an amount. */
export function cents(text: string) {
  const plain = text.replaceAll(",", "").trim();
  return /^\d{1,10}(\.\d{1,2})?$/.test(plain) ? Math.round(Number(plain) * 100) : undefined;
}

/** What the payment companies have sent to the bank account of the platform. */
export function DepositsPage() {
  const { t } = useTranslation();
  const { day } = useDates();
  const money = useMoney();
  const { data, error, refetch } = useQuery({
    queryKey: ["deposits"],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/admin/deposits", { signal })).data,
    retry: false,
  });
  if (!data) return <Waiting error={error} retry={refetch} own={errors} />;
  const late = data.waiting.filter((payment) => payment.late).length;
  return (
    <div className="flex max-w-6xl flex-col gap-5">
      <h1 className="text-2xl font-bold">{t("adminDeposits")}</h1>
      <p className="text-muted">{t("depositHelp")}</p>
      {late > 0 && <p className="rounded-xl bg-orange/10 p-4 font-semibold text-orange-text">{t("depositLateHelp", { count: late, days: data.lateAfterDays })}</p>}
      {data.waiting.length === 0 ? (
        <Panel title={t("depositWaiting")}>
          <p className="text-muted">{t("depositNoneWaiting")}</p>
        </Panel>
      ) : (
        <NewDeposit waiting={data.waiting} />
      )}
      <Panel title={t("depositAll")}>
        {data.deposits.length === 0 ? (
          <p className="text-muted">{t("depositNone")}</p>
        ) : (
          <MoveTable
            head={["depositDay", "depositNumber", "depositPayments", "depositFeeShort", "depositRefundsShort", "payReceived"]}
            rows={data.deposits.map((deposit) => ({
              key: deposit.id,
              cells: [
                day(deposit.receivedOn),
                <span key="number" className="flex flex-wrap items-center gap-2">
                  {deposit.reference}
                  {deposit.test && <Pill tone="wait">{t("refundsTest")}</Pill>}
                </span>,
                t("depositChosen", { count: deposit.payments, amount: money(deposit.paymentsTotal) }),
                money(deposit.fee),
                money(deposit.refunds),
                <strong key="arrived">{money(deposit.arrived)}</strong>,
              ],
            }))}
          />
        )}
      </Panel>
    </div>
  );
}

function NewDeposit({ waiting }: { waiting: WaitingPayment[] }) {
  const { t } = useTranslation();
  const { dayTime, today } = useDates();
  const money = useMoney();
  const queries = useQueryClient();
  const [chosen, setChosen] = useState<ReadonlySet<string>>(new Set());
  const [reference, setReference] = useState("");
  const [receivedOn, setReceivedOn] = useState(today);
  const [fee, setFee] = useState("0");
  const [refunds, setRefunds] = useState("0");
  const [arrived, setArrived] = useState("");
  // Only payments that still wait, also after the page has loaded again.
  const payments = waiting.filter((payment) => chosen.has(payment.id));
  const total = payments.reduce((sum, payment) => sum + Math.round(payment.amount * 100), 0);
  const [feeCents, refundCents, arrivedCents] = [cents(fee), cents(refunds), cents(arrived)];
  const should = feeCents === undefined || refundCents === undefined ? undefined : total - feeCents - refundCents;
  const wrong = arrivedCents !== undefined && should !== undefined && payments.length > 0 && arrivedCents !== should;
  const save = useMutation({
    mutationFn: () =>
      api.POST("/api/v1/admin/deposits", {
        body: {
          reference: reference.trim(),
          receivedOn,
          paymentIds: payments.map((payment) => payment.id),
          fee: (feeCents ?? 0) / 100,
          refunds: (refundCents ?? 0) / 100,
          arrived: (arrivedCents ?? 0) / 100,
        },
      }),
    onSuccess: () => {
      setChosen(new Set());
      setReference("");
      setFee("0");
      setRefunds("0");
      setArrived("");
    },
    onSettled: () => Promise.all([queries.invalidateQueries({ queryKey: ["deposits"] }), queries.invalidateQueries({ queryKey: ["payouts"] })]),
  });
  const choose = (id: string, on: boolean) => setChosen(new Set(on ? [...chosen, id] : [...chosen].filter((other) => other !== id)));
  const box = "size-5 accent-blue";
  return (
    <form
      className="grid items-start gap-5 xl:grid-cols-[minmax(0,2fr)_minmax(0,1fr)]"
      onSubmit={(event) => {
        event.preventDefault();
        save.mutate();
      }}
    >
      <Panel title={t("depositWaiting")}>
        <label className="flex min-h-11 items-center gap-3 font-semibold">
          <input
            type="checkbox"
            className={box}
            checked={payments.length === waiting.length}
            onChange={(event) => setChosen(new Set(event.target.checked ? waiting.map((payment) => payment.id) : []))}
          />
          {t("depositChooseAll")}
        </label>
        <ul className="flex flex-col">
          {waiting.map((payment) => (
            <li key={payment.id} className="flex flex-wrap items-center justify-between gap-x-4 border-t border-line py-2">
              <label className="flex min-h-11 min-w-0 items-center gap-3">
                <input type="checkbox" className={box} checked={chosen.has(payment.id)} onChange={(event) => choose(payment.id, event.target.checked)} />
                <span className="flex min-w-0 flex-col">
                  <span className="font-semibold">{`${money(payment.amount)} · ${payment.booking}`}</span>
                  <span className="text-sm wrap-anywhere text-muted">{[dayTime(payment.paidAt), payment.reference].filter(Boolean).join(" · ")}</span>
                </span>
              </label>
              <span className="flex flex-wrap items-center gap-2">
                {payment.late && <Pill tone="bad">{t("depositLate")}</Pill>}
                {payment.refunded && <Pill tone="plain">{t("depositRefunded")}</Pill>}
                {payment.test && <Pill tone="wait">{t("refundsTest")}</Pill>}
                <Link to={bookingPath(payment.booking)} className="inline-flex min-h-11 items-center text-blue-dark underline">
                  {t("moneyTitle", { reference: payment.booking })}
                </Link>
              </span>
            </li>
          ))}
        </ul>
      </Panel>
      <Panel title={t("depositNew")}>
        <p className="font-semibold">{t("depositChosen", { count: payments.length, amount: money(total / 100) })}</p>
        <Field label={t("depositNumber")} maxLength={100} value={reference} onChange={(event) => setReference(event.target.value)} />
        <Field label={t("depositDay")} type="date" max={today} value={receivedOn} onChange={(event) => setReceivedOn(event.target.value)} />
        <Field label={t("depositFee")} inputMode="decimal" value={fee} onChange={(event) => setFee(event.target.value)} />
        <Field label={t("depositRefunds")} inputMode="decimal" value={refunds} onChange={(event) => setRefunds(event.target.value)} />
        <Field
          label={t("depositArrived")}
          inputMode="decimal"
          value={arrived}
          onChange={(event) => setArrived(event.target.value)}
          error={wrong ? t("depositShould", { amount: money(should / 100) }) : undefined}
        />
        <Failure error={save.error} own={errors} />
        <Button type="submit" disabled={save.isPending || payments.length === 0 || !reference.trim() || !receivedOn || arrivedCents === undefined || arrivedCents !== should}>
          {t("depositSave")}
        </Button>
      </Panel>
    </form>
  );
}
