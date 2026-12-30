import { ApiError } from "@marketplace/api-client";
import { Button, Card, MessagePage, Status } from "@marketplace/design-system";
import { useState } from "react";
import { useTranslation } from "react-i18next";
import { Link } from "react-router";
import { type Approval, type Opening, useChangeOpening, useOpening } from "./api";
import { EndDialog, RecordDialog } from "./dialogs";
import { kindList, kinds, states } from "./names";

type Dialog = { name: "record"; kind: Approval["kind"] } | { name: "end"; approval: Approval };

export function ApprovalsPage() {
  const { t } = useTranslation();
  const { data, error, isPending, refetch } = useOpening();
  const [dialog, setDialog] = useState<Dialog>();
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

  const show = (next: Dialog) => {
    setSaved(false);
    setDialog(next);
  };
  const closing = {
    onClose: () => setDialog(undefined),
    onSaved: () => {
      setDialog(undefined);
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
      <div className="grid items-start gap-5 xl:grid-cols-2">
        <Card className="flex flex-col gap-4">
          <h2 className="text-lg font-bold">{t("approvalsBoth")}</h2>
          {kindList.map((kind) => (
            <KindSection key={kind} kind={kind} approvals={data.approvals} show={show} />
          ))}
        </Card>
        <OpeningCard opening={data} />
      </div>
      {past.length > 0 && (
        <Card className="flex flex-col gap-4">
          <h2 className="text-lg font-bold">{t("approvalsPast")}</h2>
          <ul className="flex flex-col gap-4">
            {past.map((approval) => (
              <li key={approval.id} className="border-t border-line pt-4">
                <p className="font-semibold">{t(kinds[approval.kind])}</p>
                <Details approval={approval} />
              </li>
            ))}
          </ul>
        </Card>
      )}
      {dialog?.name === "record" && <RecordDialog kind={dialog.kind} {...closing} />}
      {dialog?.name === "end" && <EndDialog approval={dialog.approval} {...closing} />}
    </div>
  );
}

const isCurrent = ({ state }: Approval) => state === "VALID" || state === "PLANNED";

function OpeningCard({ opening: { open, approved } }: { opening: Opening }) {
  const { t } = useTranslation();
  const change = useChangeOpening();
  return (
    <Card className="flex flex-col gap-4">
      <div className="flex flex-wrap items-center justify-between gap-x-4 gap-y-1">
        <h2 className="text-lg font-bold">{t("openingTitle")}</h2>
        <Status tone={open ? "success" : "pending"}>{t(open ? "openingOpen" : "openingClosed")}</Status>
      </div>
      {!approved && <p>{t("openingNeedsBoth")}</p>}
      {approved && (
        <Button
          variant={open ? "outline" : "primary"}
          disabled={change.isPending}
          onClick={() => change.mutate({ kind: "open", open: !open })}
          className="self-start"
        >
          {t(open ? "openingClose" : "openingStart")}
        </Button>
      )}
      {change.error && (
        <p role="alert" className="font-medium text-danger">
          {t(change.error instanceof ApiError && change.error.code === "APPROVALS_MISSING" ? "openingNeedsBoth" : "errorNotSaved")}
        </p>
      )}
      <p className="text-muted">{t("openingNote")}</p>
      <Link to="/business-rules?for=CAR_SHARING" className="flex min-h-11 items-center text-blue-dark underline">
        {t("openingRules")}
      </Link>
    </Card>
  );
}

interface KindSectionProps {
  kind: Approval["kind"];
  approvals: Approval[];
  show: (dialog: Dialog) => void;
}

function KindSection({ kind, approvals, show }: KindSectionProps) {
  const { t } = useTranslation();
  const name = t(kinds[kind]);
  const current = approvals.filter((approval) => approval.kind === kind && isCurrent(approval));
  return (
    <section aria-label={name} className="flex flex-col gap-3 border-t border-line pt-4">
      <div className="flex flex-wrap items-center justify-between gap-2">
        <h3 className="font-semibold">{name}</h3>
        <Button variant="outline" aria-label={`${t("approvalRecord")}: ${name}`} onClick={() => show({ name: "record", kind })}>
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
            onClick={() => show({ name: "end", approval })}
            className="min-h-11 cursor-pointer px-2 font-medium text-danger underline"
          >
            {t("approvalEnd")}
          </button>
        </div>
      ))}
    </section>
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
