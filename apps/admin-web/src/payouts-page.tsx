import type { components } from "@marketplace/api-client";
import { Button, Card, Panel, Pill } from "@marketplace/design-system";
import { api, Failure, Field, MoveTable, payoutErrors, PayoutPill, saveFile, useDates, useMoney, Waiting } from "@marketplace/web-core";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { useState } from "react";
import { useTranslation } from "react-i18next";
import { Link } from "react-router";

type AdminPayout = components["schemas"]["AdminPayout"];
type PayoutFile = components["schemas"]["PayoutFile"];
export type PayoutService = AdminPayout["payout"]["service"];

const linkStyle = "inline-flex min-h-11 items-center font-semibold text-blue-dark underline";

/** Every change of a payout, and after it the pages load again. */
function usePayoutChange<Input = void>(change: (input: Input) => Promise<unknown>) {
  const queries = useQueryClient();
  return useMutation({ mutationFn: change, onSettled: () => queries.invalidateQueries({ queryKey: ["payouts"] }) });
}

/** An admin has something to do, or waits for the answer of the bank. */
export const isOpen = ({ payout }: AdminPayout) => ["TO_APPROVE", "NO_ACCOUNT", "RETURNED", "SENT", "ON_HOLD"].includes(payout.state);

export const usePayoutBoard = (service: PayoutService | undefined) =>
  useQuery({
    queryKey: ["payouts", service],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/admin/payouts", { params: { query: { service } }, signal })).data,
    refetchInterval: 30_000,
    retry: false,
    enabled: service !== undefined,
  });

/** Companies and car owners are paid apart, each with their own list for the bank. */
export function PayoutsPage({ service }: { service: PayoutService }) {
  const { t } = useTranslation();
  const { day } = useDates();
  const money = useMoney();
  const vans = service === "VAN";
  const { data, error, refetch } = usePayoutBoard(service);
  const list = usePayoutChange(() => api.POST("/api/v1/admin/payout-files", { params: { query: { service } } }));
  if (!data) return <Waiting error={error} retry={refetch} own={payoutErrors} />;
  const ready = data.payouts.filter(({ payout }) => payout.state === "READY");
  const open = data.payouts.filter(isOpen);
  const held = data.payouts.filter(({ payout }) => payout.state === "ON_HOLD").reduce((sum, { payout }) => sum + payout.amount, 0);
  return (
    <div className="flex max-w-6xl flex-col gap-5">
      <h1 className="text-2xl font-bold">{t(vans ? "adminPayouts" : "ruleOwnerPayout")}</h1>
      <p className="text-muted">{t("payoutHelp")}</p>
      <Panel title={t("payoutReady")}>
        <p className="font-semibold">
          {ready.length === 0
            ? t("payoutNoneReady")
            : t("payoutReadySum", { count: ready.length, amount: money(ready.reduce((sum, { payout }) => sum + payout.amount, 0)) })}
        </p>
        <Failure error={list.error} own={payoutErrors} />
        {ready.length > 0 && (
          <Button className="self-start" disabled={list.isPending} onClick={() => list.mutate()}>
            {t("payoutMakeList")}
          </Button>
        )}
      </Panel>
      {data.files.length > 0 && (
        <Panel title={t("payoutLists")}>
          <p className="text-muted">{t("payoutListLayout")}</p>
          <ul className="flex flex-col gap-3">
            {data.files.map((file) => (
              <li key={file.id}>
                <BankList file={file} />
              </li>
            ))}
          </ul>
        </Panel>
      )}
      <Panel title={t("payoutOpen")}>
        {held > 0 && <p className="font-semibold">{t("holdTotal", { amount: money(held) })}</p>}
        {open.length === 0 ? (
          <p className="text-muted">{t("payoutNothingOpen")}</p>
        ) : (
          <ul className="flex flex-col gap-3">
            {open.map((one) => (
              <li key={one.payout.id}>
                <OpenPayout one={one} />
              </li>
            ))}
          </ul>
        )}
      </Panel>
      {vans && <MissingCash />}
      <Panel title={t("payoutAll")}>
        {data.payouts.length === 0 ? (
          <p className="text-muted">{t("earnNone")}</p>
        ) : (
          <MoveTable
            head={["earnDay", vans ? "payoutCompany" : "payoutCarOwner", "earnPaid", "earnCommission", ...(vans ? (["earnMoved", "payoutCash"] as const) : []), "payoutToBank", "earnState"]}
            rows={data.payouts.map(({ payout, company }) => ({
              key: payout.id,
              cells: [
                day(payout.payoutOn),
                <Link key="open" to={`/payouts/${payout.id}`} className={linkStyle}>
                  {company}
                </Link>,
                money(payout.customers),
                money(payout.commission),
                ...(vans ? [money(payout.moved), money(payout.cash)] : []),
                <strong key="amount">{money(payout.amount)}</strong>,
                <PayoutPill key="state" payout={payout} paid="payReceived" />,
              ],
            }))}
          />
        )}
      </Panel>
    </div>
  );
}

/** Without a record of the cash, nobody knows what the company has, so its trip cannot be paid out. */
function MissingCash() {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const money = useMoney();
  const { data, error, refetch } = useQuery({
    queryKey: ["payouts", "cash"],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/admin/cash", { signal })).data,
    refetchInterval: 30_000,
    retry: false,
  });
  if (!data) return <Waiting part error={error} retry={refetch} own={payoutErrors} />;
  if (data.length === 0) return null;
  return (
    <Panel title={t("cashMissing")}>
      <p className="text-muted">{t("cashMissingHelp")}</p>
      <MoveTable
        head={["cashBooking", "payoutCompany", "earnLeaves", "cashDue", "cashOpen"]}
        rows={data.map((one) => ({
          key: one.booking,
          cells: [
            one.booking,
            <Link key="company" to={`/companies/${one.companyId}`} className={linkStyle}>
              {one.company}
            </Link>,
            dayTime(one.departsAt),
            money(one.due),
            <strong key="open">{money(one.outstanding)}</strong>,
          ],
        }))}
      />
    </Panel>
  );
}

function BankList({ file }: { file: PayoutFile }) {
  const { t } = useTranslation();
  const { dayTime, calendarDay } = useDates();
  const money = useMoney();
  const path = { params: { path: { id: file.id } } };
  const download = useMutation({
    mutationFn: async () => {
      const { data } = await api.GET("/api/v1/admin/payout-files/{id}", { ...path, parseAs: "blob" });
      if (data instanceof Blob) saveFile(data, `payouts-${calendarDay(file.createdAt)}.csv`);
    },
  });
  const paid = usePayoutChange((bankReference: string) => api.POST("/api/v1/admin/payout-files/{id}/paid", { ...path, body: { bankReference } }));
  return (
    <Card className="flex flex-col gap-3 p-4">
      <div className="flex flex-wrap items-center justify-between gap-2">
        <h3 className="font-semibold">
          {dayTime(file.createdAt)} · {money(file.total)}
        </h3>
        <span className="flex flex-wrap gap-2">
          {file.returned > 0 && <Pill tone="bad">{t("payoutListReturned", { count: file.returned })}</Pill>}
          <Pill tone={file.paid === file.transfers ? "good" : "plain"}>{t("payoutListState", { paid: file.paid, all: file.transfers })}</Pill>
        </span>
      </div>
      <Failure error={download.error ?? paid.error} own={payoutErrors} />
      <Button className="self-start" variant="outline" disabled={download.isPending} onClick={() => download.mutate()}>
        {t("payoutDownload")}
      </Button>
      {file.paid + file.returned < file.transfers && <Answer label="payoutBankNumber" button="payoutAllPaid" busy={paid.isPending} onSend={paid.mutate} />}
    </Card>
  );
}

/** What the bank says about one transfer or a whole list. */
function Answer({ label, button, busy, onSend, max = 100 }: { label: "payoutBankNumber" | "payoutReturnReason"; button: "payoutAllPaid" | "payoutPaid" | "payoutWasReturned"; busy: boolean; onSend: (text: string) => void; max?: number }) {
  const { t } = useTranslation();
  const [text, setText] = useState("");
  return (
    <form
      className="flex flex-wrap items-end gap-3"
      onSubmit={(event) => {
        event.preventDefault();
        onSend(text.trim());
      }}
    >
      <Field label={t(label)} maxLength={max} value={text} onChange={(event) => setText(event.target.value)} />
      <Button type="submit" variant="outline" disabled={!text.trim() || busy}>
        {t(button)}
      </Button>
    </form>
  );
}

function OpenPayout({ one }: { one: AdminPayout }) {
  const { payout } = one;
  const { t } = useTranslation();
  const { day } = useDates();
  const money = useMoney();
  return (
    <Card className="flex flex-col gap-3 p-4">
      <div className="flex flex-wrap items-center justify-between gap-2">
        <Link to={`/payouts/${payout.id}`} className={linkStyle}>
          {one.company}
        </Link>
        <PayoutPill payout={payout} paid="payReceived" />
      </div>
      <p className="font-semibold">{money(payout.amount)}</p>
      <p className="text-sm text-muted">
        {[day(payout.payoutOn), payout.bank, payout.accountEndsWith && t("payoutEnding", { digits: payout.accountEndsWith })].filter(Boolean).join(" · ")}
      </p>
      <PayoutActions one={one} />
    </Card>
  );
}

export function PayoutActions({ one: { payout, companyId, transferId, returnedBecause, heldBecause } }: { one: AdminPayout }) {
  const { t } = useTranslation();
  const path = { params: { path: { id: payout.id } } };
  const transfer = { params: { path: { id: transferId ?? "" } } };
  const approve = usePayoutChange(() => api.POST("/api/v1/admin/payouts/{id}/approve", path));
  const again = usePayoutChange(() => api.POST("/api/v1/admin/payouts/{id}/send-again", path));
  const paid = usePayoutChange((bankReference: string) => api.POST("/api/v1/admin/payout-transfers/{id}/paid", { ...transfer, body: { bankReference } }));
  const returned = usePayoutChange((reason: string) => api.POST("/api/v1/admin/payout-transfers/{id}/returned", { ...transfer, body: { reason } }));
  const busy = approve.isPending || again.isPending || paid.isPending || returned.isPending;
  return (
    <>
      {payout.state === "RETURNED" && returnedBecause && <p className="text-danger">{returnedBecause}</p>}
      {heldBecause && payout.state !== "SENT" && payout.state !== "PAID" && (
        <p>
          {heldBecause}{" "}
          <Link to={`/car-owners/${companyId}`} className={linkStyle}>
            {t("holdTitle")}
          </Link>
        </p>
      )}
      <Failure error={approve.error ?? again.error ?? paid.error ?? returned.error} own={payoutErrors} />
      {payout.state === "TO_APPROVE" && (
        <Button className="self-start" disabled={busy} onClick={() => approve.mutate()}>
          {t("payoutApprove")}
        </Button>
      )}
      {payout.state === "RETURNED" && (
        <Button className="self-start" disabled={busy} onClick={() => again.mutate()}>
          {t("payoutAgain")}
        </Button>
      )}
      {payout.state === "SENT" && transferId && (
        <div className="flex flex-wrap gap-5">
          <Answer label="payoutBankNumber" button="payoutPaid" busy={busy} onSend={paid.mutate} />
          <Answer label="payoutReturnReason" button="payoutWasReturned" busy={busy} onSend={returned.mutate} max={300} />
        </div>
      )}
    </>
  );
}
