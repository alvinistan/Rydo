import type { components } from "@marketplace/api-client";
import { Pill, type PillTone } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { useMutation } from "@tanstack/react-query";
import { useState } from "react";
import { useTranslation } from "react-i18next";
import { useDates } from "./dates";
import { FileButton } from "./files";
import { Failure } from "./private";

type Paper = components["schemas"]["Document"];

/** Names of the papers of companies, drivers and vehicles. */
export const paperNames: Record<string, MessageKey> = {
  IDENTITY_FRONT: "docIdentityFront",
  IDENTITY_BACK: "docIdentityBack",
  BUSINESS_REGISTRATION: "docBusiness",
  ADDRESS_PROOF: "docAddress",
  BANK_PROOF: "docBankProof",
  LICENCE_FRONT: "docLicenceFront",
  LICENCE_BACK: "docLicenceBack",
  PHOTO: "docPhoto",
  REGISTRATION: "docRegistration",
  INSURANCE: "docInsurance",
  REVENUE_LICENCE: "docRevenue",
  FITNESS: "docFitness",
  PASSENGER_PERMIT: "docPermit",
  OTHER: "docOther",
};

const paperStates: Record<Paper["status"], [PillTone, MessageKey]> = {
  PENDING: ["wait", "paperReceived"],
  ACCEPTED: ["good", "paperAccepted"],
  REJECTED: ["bad", "paperRejected"],
  EXPIRED: ["bad", "paperExpired"],
};

const checkStates: Record<string, [PillTone, MessageKey]> = {
  DRAFT: ["plain", "checkDraft"],
  PENDING: ["wait", "checkPending"],
  MORE_INFO: ["bad", "checkMoreInfo"],
  VERIFIED: ["good", "checkVerified"],
  REJECTED: ["bad", "checkRejected"],
  SUSPENDED: ["bad", "checkSuspended"],
};

export function CheckPill({ status }: { status: string }) {
  const { t } = useTranslation();
  const [tone, text] = checkStates[status] ?? ["plain", "checkDraft"];
  return <Pill tone={tone}>{t(text)}</Pill>;
}

export function PaperPill({ paper, optional }: { paper: Paper | undefined; optional?: boolean | undefined }) {
  const { t } = useTranslation();
  if (!paper) return optional ? null : <Pill tone="plain">{t("paperNeeded")}</Pill>;
  const [tone, text] = paperStates[paper.status];
  return <Pill tone={tone}>{t(text)}</Pill>;
}

/** One paper with its state, and a button to send it while that is possible. */
export function PaperRow({
  type,
  papers,
  ends,
  optional,
  locked,
  send,
}: {
  type: string;
  papers: Paper[];
  /** The paper has an end date that must be entered with it. */
  ends?: boolean;
  optional?: boolean;
  locked?: boolean;
  send: (file: File, expiresOn: string | undefined) => Promise<unknown>;
}) {
  const { t } = useTranslation();
  const { day, today } = useDates();
  const [date, setDate] = useState("");
  const paper = papers.find((p) => p.type === type);
  const name = t(paperNames[type] ?? "docOther");
  const upload = useMutation({ mutationFn: (file: File) => send(file, ends ? date : undefined), onSuccess: () => setDate("") });
  return (
    <div className="flex flex-col gap-2 border-b border-line pb-4 last:border-0 last:pb-0" data-testid={`paper-${type}`}>
      <div className="flex flex-wrap items-center gap-x-4 gap-y-2">
        <div className="flex min-w-40 flex-1 flex-col">
          <span className="font-semibold">{name}</span>
          {paper?.expiresOn && <span className="text-sm text-muted">{t("paperEnds", { date: day(paper.expiresOn) })}</span>}
        </div>
        <PaperPill paper={paper} optional={optional} />
        {!locked && (
          <div className="flex flex-wrap items-end gap-2">
            {ends && (
              <label className="flex flex-col text-sm">
                {t("paperEndDate")}
                <input
                  type="date"
                  min={today}
                  value={date}
                  onChange={(e) => setDate(e.target.value)}
                  aria-label={`${t("paperEndDate")}: ${name}`}
                  className="min-h-11 rounded-lg border border-line bg-surface px-3"
                />
              </label>
            )}
            <FileButton
              label={t(paper ? "paperReplace" : "paperUpload")}
              name={name}
              disabled={upload.isPending || (ends && date < today)}
              onFile={(file) => upload.mutate(file)}
            />
          </div>
        )}
      </div>
      <Failure error={upload.error} />
    </div>
  );
}
