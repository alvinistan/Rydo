import type { components } from "@marketplace/api-client";
import { Button, Card, Panel, Pill } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { api, Failure, Field, useDates, useMoney, Waiting } from "@marketplace/web-core";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { useState } from "react";
import { useTranslation } from "react-i18next";
import { Link } from "react-router";
import { bookingPath } from "./booking-path";

type Refund = components["schemas"]["AdminRefund"];

const errors = { FORBIDDEN: "errorAdminOnly", REFUND_NOT_FOUND: "notFoundTitle", REFUND_STATUS_WRONG: "errorRefundState" } as const;

export const refundReasons = {
  PASSENGER_CANCELLED: "refundReasonCancelled",
  MOVE_REFUSED: "refundReasonMove",
  TRIP_CANCELLED: "refundReasonCompany",
  PAID_TWICE: "refundReasonTwice",
  PAID_TOO_LATE: "refundReasonLate",
  WRONG_AMOUNT: "refundReasonAmount",
  COMPLAINT: "refundReasonComplaint",
  TEAM_CANCELLED: "refundReasonTeam",
  PRICE_DIFFERENCE: "refundReasonDifference",
  TOKEN_REFUNDED: "refundReasonToken",
} as const satisfies Record<Refund["reason"], MessageKey>;

export const refundStates = {
  REQUESTED: ["refundCheck", "wait"],
  APPROVED: ["refundApproved", "plain"],
  SENT: ["refundSent", "plain"],
  SUCCEEDED: ["refundReceived", "good"],
  FAILED: ["refundsFailed", "bad"],
  REJECTED: ["refundRefused", "bad"],
} as const satisfies Record<Refund["status"], [MessageKey, "wait" | "plain" | "good" | "bad"]>;

export function RefundsPage() {
  const { t } = useTranslation();
  const { data, error, refetch } = useQuery({
    queryKey: ["refunds"],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/admin/refunds", { signal })).data ?? [],
    refetchInterval: 30_000,
    retry: false,
  });
  if (!data) return <Waiting error={error} retry={refetch} own={errors} />;
  const waits = (refund: Refund) => refund.status === "REQUESTED" || refund.status === "FAILED";
  const others = data.filter((refund) => !waits(refund));
  return (
    <div className="flex max-w-5xl flex-col gap-5">
      <h1 className="text-2xl font-bold">{t("adminRefunds")}</h1>
      <p className="text-muted">{t("refundsHelp")}</p>
      <Panel title={t("refundsWaiting")}>{data.some(waits) ? <List refunds={data.filter(waits)} /> : <p className="text-muted">{t("refundsNoneWaiting")}</p>}</Panel>
      {others.length > 0 && (
        <Panel title={t("refundsAll")}>
          <List refunds={others} />
        </Panel>
      )}
    </div>
  );
}

const List = ({ refunds }: { refunds: Refund[] }) => (
  <ul className="flex flex-col gap-3">
    {refunds.map((refund) => (
      <li key={refund.id}>
        <Item refund={refund} />
      </li>
    ))}
  </ul>
);

function Item({ refund }: { refund: Refund }) {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const money = useMoney();
  const queries = useQueryClient();
  const [reference, setReference] = useState("");
  const path = { params: { path: { id: refund.id } } };
  const onSettled = () => queries.invalidateQueries({ queryKey: ["refunds"] });
  const approve = useMutation({ mutationFn: () => api.POST("/api/v1/admin/refunds/{id}/approve", path), onSettled });
  const arrived = useMutation({ mutationFn: () => api.POST("/api/v1/admin/refunds/{id}/arrived", { ...path, body: { reference: reference.trim() } }), onSettled });
  const [text, tone] = refundStates[refund.status];
  return (
    <Card className="flex flex-col gap-3 p-4">
      <div className="flex flex-wrap items-center justify-between gap-2">
        <Link to={bookingPath(refund.booking)} className="inline-flex min-h-11 items-center font-semibold text-blue-dark underline">
          {refund.booking}
        </Link>
        <span className="flex flex-wrap gap-2">
          {refund.test && <Pill tone="wait">{t("refundsTest")}</Pill>}
          <Pill tone={tone}>{t(text)}</Pill>
        </span>
      </div>
      <p className="font-semibold">{refund.amount === refund.paid ? money(refund.amount) : t("refundsOf", { amount: money(refund.amount), paid: money(refund.paid) })}</p>
      <p className="text-sm text-muted">{[refund.passenger, t(refundReasons[refund.reason]), dayTime(refund.createdAt), refund.bankReference].filter(Boolean).join(" · ")}</p>
      <Failure error={approve.error ?? arrived.error} own={errors} />
      {(refund.status === "REQUESTED" || refund.status === "FAILED") && (
        <Button className="self-start" disabled={approve.isPending} onClick={() => approve.mutate()}>
          {t(refund.status === "FAILED" ? "refundsAgain" : "refundsApprove")}
        </Button>
      )}
      {refund.status === "SENT" && (
        <form
          className="flex flex-wrap items-end gap-3"
          onSubmit={(event) => {
            event.preventDefault();
            arrived.mutate();
          }}
        >
          <Field label={t("refundsNumber")} maxLength={100} value={reference} onChange={(e) => setReference(e.target.value)} />
          <Button type="submit" variant="outline" disabled={!reference.trim() || arrived.isPending}>
            {t("refundsArrived")}
          </Button>
        </form>
      )}
    </Card>
  );
}
