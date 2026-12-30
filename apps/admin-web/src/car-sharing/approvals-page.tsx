import { ApiError } from "@marketplace/api-client";
import { Button, Card, MessagePage, Status } from "@marketplace/design-system";
import { useState } from "react";
import { useTranslation } from "react-i18next";
import { type Approval, type Approvals, useApprovals } from "./api";
import { EndDialog, RecordDialog, type Start } from "./dialogs";
import { kindList, kinds, methodList, methods, states } from "./names";

type Open = { dialog: "record"; start: Start } | { dialog: "end"; approval: Approval };

export function ApprovalsPage() {
  const { t } = useTranslation();
  const { data, error, isPending, refetch } = useApprovals();
  const [open, setOpen] = useState<Open>();
  const [saved, setSaved] = useState(false);

  if (isPending) return <MessagePage title={t("loading")} />;
  if (!data) {
    const refused = error instanceof ApiError && (error.status === 401 || error.status === 403);
    return (
      <MessagePage title={t(refused ? "errorAdminOnlyTitle" : "errorTitle")}>
        <p className="text-muted">{t(refused ? "errorAdminOnly" : "errorBody")}</p>
        <Button onClick={() => void refetch()}>{t("tryAgain")}</Button>
      </MessagePage>
    );
  }

  const show = (next: Open) => {
    setSaved(false);
    setOpen(next);
  };
  const dialog = {
    onClose: () => setOpen(undefined),
    onSaved: () => {
      setOpen(undefined);
      setSaved(true);
    },
  };
  const past = data.approvals.filter((approval) => !isCurrent(approval));

  return (
    <div className="flex flex-col gap-5">
      <div>
        <div className="flex flex-wrap items-center gap-x-6">
          <h1 className="text-2xl font-bold">{t("approvalsTitle")}</h1>
          <div aria-live="polite">{saved && <Status tone="success">{t("savedMessage")}</Status>}</div>
        </div>
        <p className="text-muted">{t("approvalsIntro")}</p>
      </div>
      <div className="grid gap-5 xl:grid-cols-2">
        {methodList.map((method) => (
          <MethodCard key={method} method={method} data={data} show={show} />
        ))}
      </div>
      <p className="text-muted">{t("approvalsNote")}</p>
      {past.length > 0 && (
        <Card className="flex flex-col gap-4">
          <h2 className="text-lg font-bold">{t("approvalsPast")}</h2>
          <ul className="flex flex-col gap-4">
            {past.map((approval) => (
              <li key={approval.id} className="border-t border-line pt-4">
                <p className="font-semibold">
                  {t(methods[approval.pricingMethod])}: {t(kinds[approval.kind])}
                </p>
                <Details approval={approval} />
              </li>
            ))}
          </ul>
        </Card>
      )}
      {open?.dialog === "record" && <RecordDialog start={open.start} {...dialog} />}
      {open?.dialog === "end" && <EndDialog approval={open.approval} {...dialog} />}
    </div>
  );
}

const isCurrent = ({ state }: Approval) => state === "VALID" || state === "PLANNED";

interface MethodCardProps {
  method: Approval["pricingMethod"];
  data: Approvals;
  show: (open: Open) => void;
}

function MethodCard({ method, data, show }: MethodCardProps) {
  const { t } = useTranslation();
  const isOpen = data.openMethods.includes(method);
  return (
    <Card className="flex flex-col gap-4">
      <div className="flex flex-wrap items-center justify-between gap-x-4 gap-y-1">
        <h2 className="text-lg font-bold">{t(methods[method])}</h2>
        <Status tone={isOpen ? "success" : "pending"}>{t(isOpen ? "pricingOpen" : "statusOff")}</Status>
      </div>
      {kindList.map((kind) => {
        const current = data.approvals.filter((a) => a.pricingMethod === method && a.kind === kind && isCurrent(a));
        const name = `${t(methods[method])}, ${t(kinds[kind])}`;
        return (
          <section key={kind} aria-label={name} className="flex flex-col gap-3 border-t border-line pt-4">
            <div className="flex flex-wrap items-center justify-between gap-2">
              <h3 className="font-semibold">{t(kinds[kind])}</h3>
              <Button
                variant="outline"
                aria-label={`${t("approvalRecord")}: ${name}`}
                onClick={() => show({ dialog: "record", start: { pricingMethod: method, kind } })}
              >
                {t("approvalRecord")}
              </Button>
            </div>
            {current.length === 0 && <p className="text-muted">{t("approvalNone")}</p>}
            {current.map((approval) => (
              <div key={approval.id} className="flex flex-wrap items-end justify-between gap-2">
                <Details approval={approval} />
                <button
                  type="button"
                  aria-label={`${t("approvalEnd")}: ${name}, ${approval.approvedBy}`}
                  onClick={() => show({ dialog: "end", approval })}
                  className="min-h-11 cursor-pointer px-2 font-medium text-danger underline"
                >
                  {t("approvalEnd")}
                </button>
              </div>
            ))}
          </section>
        );
      })}
    </Card>
  );
}

function Details({ approval }: { approval: Approval }) {
  const { t, i18n } = useTranslation();
  const date = (day: string) =>
    new Intl.DateTimeFormat(`${i18n.language}-LK`, { dateStyle: "medium", timeZone: "UTC" }).format(new Date(day));
  return (
    <div className="min-w-0 wrap-anywhere">
      <p>
        <span className="font-semibold">{t(states[approval.state])}</span>
        {" · "}
        {t("approvalPeriod", { from: date(approval.validFrom), until: date(approval.validUntil) })}
      </p>
      <p>{approval.approvedBy}</p>
      <p className="text-sm text-muted">{approval.document}</p>
      {approval.endReason && <p className="text-sm text-muted">{t("approvalEndedBecause", { reason: approval.endReason })}</p>}
    </div>
  );
}
