import { Button, inputStyle, Panel } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { CheckPill, Failure, paperNames, PaperPill, PrivateFile, useDates } from "@marketplace/web-core";
import { type ReactNode, useId, useState } from "react";
import { useTranslation } from "react-i18next";
import { Link } from "react-router";
import { type CheckKind, type HistoryEntry, type Paper, useItems, waits } from "./api";
import { names } from "./dashboard-page";

export type Choice = "APPROVE" | "MORE_INFO" | "REJECT" | "SUSPEND" | "RESTORE";
const choices = {
  APPROVE: "reviewApprove",
  MORE_INFO: "reviewMoreInfo",
  REJECT: "reviewReject",
  SUSPEND: "reviewSuspend",
  RESTORE: "reviewRestore",
} as const satisfies Record<Choice, MessageKey>;

const errors = {
  MESSAGE_NEEDED: "reviewErrorMessage",
  OWN_CHECK: "reviewErrorOwn",
  PAPERS_NOT_CHECKED: "reviewErrorPapers",
  NEW_DOCUMENT: "reviewErrorChanged",
  DECISION_NOT_POSSIBLE: "reviewErrorChanged",
  ALREADY_DECIDED: "reviewErrorChanged",
  SEATS_NEEDED: "reviewErrorSeats",
  SEATS_WRONG: "reviewErrorSeats",
  LICENCE_DETAILS_NEEDED: "reviewErrorLicence",
} as const;

/** What an admin can decide in this state. */
export function possible(status: string, renewal = false): Choice[] {
  if (status === "SUSPENDED") return ["RESTORE"];
  if (status === "PENDING") return ["APPROVE", "MORE_INFO", "REJECT"];
  if (renewal) return ["APPROVE", "MORE_INFO", "SUSPEND"];
  return status === "VERIFIED" ? ["SUSPEND"] : [];
}

export interface Decided {
  decision: Choice;
  message?: string;
  refusedDocuments?: string[];
}

export function DecisionPanel({
  options,
  papers = [],
  error,
  busy,
  onDecide,
  children,
}: {
  options: Choice[];
  /** Those that can be asked for again. */
  papers?: Paper[];
  error: unknown;
  busy: boolean;
  onDecide: (decided: Decided) => void;
  /** What must be entered for an approval. */
  children?: ReactNode;
}) {
  const { t } = useTranslation();
  const [choice, setChoice] = useState<Choice>();
  const [message, setMessage] = useState("");
  const [again, setAgain] = useState<string[]>([]);
  const [checked, setChecked] = useState(false);
  const id = useId();
  if (options.length === 0) return null;
  const needsMessage = choice !== undefined && choice !== "APPROVE" && choice !== "RESTORE";
  const refuses = choice === "MORE_INFO" || choice === "REJECT";
  const messageMissing = checked && needsMessage && !message.trim();
  return (
    <Panel title={t("reviewDecision")}>
      <form
        noValidate
        className="flex flex-col gap-4"
        onSubmit={(event) => {
          event.preventDefault();
          setChecked(true);
          if (!choice || (needsMessage && !message.trim())) return;
          onDecide({
            decision: choice,
            ...(needsMessage && { message: message.trim() }),
            ...(refuses && again.length > 0 && { refusedDocuments: again }),
          });
        }}
      >
        <fieldset className="flex flex-col">
          <legend className="sr-only">{t("reviewDecision")}</legend>
          {options.map((option) => (
            <label key={option} className="flex min-h-11 items-center gap-3">
              <input type="radio" name="decision" className="size-5 shrink-0" checked={choice === option} onChange={() => setChoice(option)} />
              {t(choices[option])}
            </label>
          ))}
        </fieldset>
        {choice === "APPROVE" && children}
        {refuses && papers.length > 0 && (
          <fieldset className="flex flex-col">
            <legend className="font-semibold">{t("reviewSendAgain")}</legend>
            {papers.map((paper) => (
              <label key={paper.id} className="flex min-h-11 items-center gap-3">
                <input
                  type="checkbox"
                  className="size-5 shrink-0"
                  checked={again.includes(paper.id)}
                  onChange={(e) => setAgain(e.target.checked ? [...again, paper.id] : again.filter((x) => x !== paper.id))}
                />
                {t(paperNames[paper.type] ?? "docOther")}
              </label>
            ))}
          </fieldset>
        )}
        {needsMessage && (
          <div className="flex flex-col gap-1.5">
            <label htmlFor={id} className="text-sm font-semibold">
              {t("reviewMessage")}
            </label>
            <textarea
              id={id}
              rows={3}
              maxLength={500}
              value={message}
              onChange={(e) => setMessage(e.target.value)}
              aria-invalid={messageMissing}
              aria-describedby={messageMissing ? `${id}-error` : undefined}
              className={inputStyle}
            />
            {messageMissing && (
              <p id={`${id}-error`} role="alert" className="font-medium text-danger">
                {t("reviewErrorMessage")}
              </p>
            )}
          </div>
        )}
        <Failure error={error} own={errors} />
        <Button type="submit" className="self-start" disabled={!choice || busy}>
          {t("reviewSave")}
        </Button>
      </form>
    </Panel>
  );
}

/** Heading with the state, and the way back and to the next one that waits. */
export function CheckHeader({ kind, id, title, detail, status, saved }: { kind: CheckKind; id: string; title: string; detail: string; status: string; saved: boolean }) {
  const { t } = useTranslation();
  const next = useItems(kind).data?.find((item) => waits(item) && item.id !== id);
  return (
    <header className="flex flex-col gap-1">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <Link to={`/${kind}`} className="inline-flex min-h-11 items-center text-blue-dark underline">
          {t(names[kind])}
        </Link>
        {next && (
          <Button asChild variant={saved ? "primary" : "outline"}>
            <Link to={`/${kind}/${next.id}`}>{t("reviewNext")}</Link>
          </Button>
        )}
      </div>
      <div className="flex flex-wrap items-center gap-3">
        <h1 className="text-2xl font-bold">{title}</h1>
        <CheckPill status={status} />
      </div>
      <p className="text-muted">{detail}</p>
      <div aria-live="polite">{saved && <p className="font-semibold text-green-text">{t("savedMessage")}</p>}</div>
    </header>
  );
}

export function Papers({ papers, open }: { papers: Paper[]; open: (id: string) => Promise<{ data?: unknown }> }) {
  const { t } = useTranslation();
  const { day } = useDates();
  return (
    <Panel title={t("reviewPapers")}>
      <div className="grid gap-5 sm:grid-cols-2">
        {papers.map((paper) => {
          const name = t(paperNames[paper.type] ?? "docOther");
          return (
            <div key={paper.id} className="flex min-w-0 flex-col gap-2">
              <div className="flex flex-wrap items-center justify-between gap-2">
                <span className="font-semibold">{name}</span>
                <PaperPill paper={paper} />
              </div>
              {paper.expiresOn && <span className="text-sm text-muted">{t("paperEnds", { date: day(paper.expiresOn) })}</span>}
              <PrivateFile id={paper.id} alt={name} load={() => open(paper.id)} />
            </div>
          );
        })}
      </div>
    </Panel>
  );
}

export function History({ entries }: { entries: HistoryEntry[] }) {
  const { t } = useTranslation();
  const { dayOf } = useDates();
  if (entries.length === 0) return null;
  return (
    <Panel title={t("reviewHistory")}>
      <ol className="flex flex-col gap-3">
        {entries.map((entry) => (
          <li key={entry.at + entry.toStatus} className="flex flex-col items-start gap-1">
            <CheckPill status={entry.toStatus} />
            <span className="text-sm text-muted">{[dayOf(entry.at), entry.decidedBy].filter(Boolean).join(", ")}</span>
            {entry.reason && <span className="wrap-anywhere">{entry.reason}</span>}
          </li>
        ))}
      </ol>
    </Panel>
  );
}
