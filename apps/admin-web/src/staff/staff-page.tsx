import type { components } from "@marketplace/api-client";
import { Button, Panel, Pill, type PillTone } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { api, errorText, Field, MoveTable, useDates, Waiting } from "@marketplace/web-core";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { type ReactNode, useState } from "react";
import { useTranslation } from "react-i18next";
import { INVITATION } from "./invitation-page";

type Member = components["schemas"]["StaffMember"];
type StaffLink = components["schemas"]["StaffLink"];

const errors = {
  FORBIDDEN: "errorAdminOnly",
  CODE_WRONG: "errorStaffCode",
  EMAIL_IN_USE: "teamEmailInUse",
  STAFF_SELF: "teamSelf",
  STAFF_NOT_FOUND: "teamGone",
  VALIDATION_FAILED: "teamCheck",
} as const satisfies Record<string, MessageKey>;

const states = {
  ACTIVE: ["teamActive", "good"],
  INVITED: ["teamInvited", "wait"],
  EXPIRED: ["teamExpired", "bad"],
} as const satisfies Record<Member["state"], [MessageKey, PillTone]>;

type Step = { kind: "add" } | { kind: "link" | "remove"; member: Member };

/** Everybody who can use this website. Each change needs a fresh code from the authenticator app of the admin. */
export function StaffPage() {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const queries = useQueryClient();
  const staff = useQuery({ queryKey: ["staff"], queryFn: async ({ signal }) => (await api.GET("/api/v1/admin/staff", { signal })).data });
  const [step, setStep] = useState<Step>();
  const [made, setMade] = useState<{ name: string; link: StaffLink }>();
  const open = (next: Step) => {
    setMade(undefined);
    setStep(next);
  };
  const done = (name: string, link: StaffLink | undefined) => {
    setStep(undefined);
    setMade(link && { name, link });
    return queries.invalidateQueries({ queryKey: ["staff"] });
  };

  return (
    <div className="flex max-w-6xl flex-col gap-5">
      <div className="flex flex-wrap items-start justify-between gap-3">
        <div className="min-w-0">
          <h1 className="text-2xl font-bold">{t("teamTitle")}</h1>
          <p className="text-muted">{t("teamHelp")}</p>
        </div>
        <Button onClick={() => open({ kind: "add" })}>{t("teamAdd")}</Button>
      </div>
      {made && <NewLink name={made.name} link={made.link} />}
      {step?.kind === "add" && <AddForm close={() => setStep(undefined)} done={done} />}
      {step && step.kind !== "add" && (
        <ChangeForm key={step.member.id + step.kind} kind={step.kind} member={step.member} close={() => setStep(undefined)} done={done} />
      )}
      <Panel title={t("teamAll")}>
        {!staff.data ? (
          <Waiting part error={staff.error} retry={staff.refetch} own={errors} />
        ) : (
          <MoveTable
            head={["teamName", "staffEmail", "teamState", "teamLastLogin", "teamActions"]}
            rows={staff.data.map((member) => {
              const [text, tone] = states[member.state];
              return {
                key: member.id,
                cells: [
                  <span key="name" className="font-semibold">
                    {member.name ?? t("manageNoName")}
                    {member.you && <span className="font-normal text-muted">{` (${t("teamYou")})`}</span>}
                  </span>,
                  <span key="email" className="break-all">
                    {member.email}
                  </span>,
                  <span key="state" className="flex flex-col items-start gap-1">
                    <Pill tone={tone}>{t(text)}</Pill>
                    {member.invitedUntil && <span className="text-sm text-muted">{t("teamUntil", { time: dayTime(member.invitedUntil) })}</span>}
                  </span>,
                  member.lastLogin ? dayTime(member.lastLogin) : t("teamNever"),
                  member.you ? (
                    <span key="you" className="text-sm text-muted">
                      {t("teamSelf")}
                    </span>
                  ) : (
                    <span key="actions" className="flex flex-wrap gap-2">
                      <Button variant="outline" onClick={() => open({ kind: "link", member })}>
                        {t("teamNewLink")}
                      </Button>
                      <Button variant="outline" onClick={() => open({ kind: "remove", member })}>
                        {t("teamRemove")}
                      </Button>
                    </span>
                  ),
                ],
              };
            })}
          />
        )}
      </Panel>
    </div>
  );
}

type Done = (name: string, link: StaffLink | undefined) => unknown;

function AddForm({ close, done }: { close: () => void; done: Done }) {
  const { t } = useTranslation();
  const [name, setName] = useState("");
  const [email, setEmail] = useState("");
  return (
    <CodeForm
      title={t("teamAdd")}
      help={t("teamAddHelp")}
      action={t("teamMakeLink")}
      ready={name.trim() !== "" && email.trim() !== ""}
      close={close}
      send={async (code) => done(name.trim(), (await api.POST("/api/v1/admin/staff", { body: { name: name.trim(), email: email.trim(), code } })).data)}
    >
      <Field label={t("teamName")} autoComplete="off" maxLength={100} value={name} onChange={(event) => setName(event.target.value)} />
      <Field label={t("staffEmail")} type="email" autoComplete="off" maxLength={200} value={email} onChange={(event) => setEmail(event.target.value)} />
    </CodeForm>
  );
}

function ChangeForm({ kind, member, close, done }: { kind: "link" | "remove"; member: Member; close: () => void; done: Done }) {
  const { t } = useTranslation();
  const name = member.name ?? member.email;
  const params = { path: { id: member.id } };
  return (
    <CodeForm
      title={t(kind === "link" ? "teamLinkTitle" : "teamRemoveTitle", { name })}
      help={t(kind === "link" ? "teamLinkHelp" : "teamRemoveHelp")}
      action={t(kind === "link" ? "teamMakeLink" : "teamRemove")}
      ready
      close={close}
      send={async (code) => {
        if (kind === "link") return done(name, (await api.POST("/api/v1/admin/staff/{id}/link", { params, body: { code } })).data);
        await api.POST("/api/v1/admin/staff/{id}/remove", { params, body: { code } });
        return done(name, undefined);
      }}
    />
  );
}

interface CodeFormProps {
  title: string;
  help: string;
  action: string;
  ready: boolean;
  close: () => void;
  send: (code: string) => Promise<unknown>;
  children?: ReactNode;
}

function CodeForm({ title, help, action, ready, close, send, children }: CodeFormProps) {
  const { t } = useTranslation();
  const [code, setCode] = useState("");
  // A code works once, so a wrong try always needs the next one.
  const change = useMutation({ mutationFn: () => send(code), onError: () => setCode("") });
  return (
    <Panel title={title}>
      <form
        noValidate
        className="flex max-w-md flex-col gap-4"
        onSubmit={(event) => {
          event.preventDefault();
          change.mutate();
        }}
      >
        <p>{help}</p>
        {children}
        <Field
          label={t("codeLabel")}
          inputMode="numeric"
          autoComplete="one-time-code"
          maxLength={6}
          value={code}
          onChange={(event) => setCode(event.target.value.replace(/\D/g, ""))}
        />
        <p className="text-sm text-muted">{t("teamCodeHelp")}</p>
        {change.error && (
          <p role="alert" className="font-medium text-danger">
            {t(errorText(change.error, errors))}
          </p>
        )}
        <div className="flex flex-wrap gap-3">
          <Button type="submit" disabled={!ready || code.length !== 6 || change.isPending}>
            {action}
          </Button>
          <Button variant="outline" onClick={close}>
            {t("teamBack")}
          </Button>
        </div>
      </form>
    </Panel>
  );
}

function NewLink({ name, link }: { name: string; link: StaffLink }) {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const [copied, setCopied] = useState(false);
  const address = `${window.location.origin}${INVITATION}#${link.token}`;
  return (
    <Panel title={t("teamLinkReady", { name })}>
      <div role="status" className="flex flex-col items-start gap-3">
        <p>{t("teamLinkPass", { time: dayTime(link.validUntil) })}</p>
        <code data-testid="staff-link" className="max-w-full rounded-lg bg-canvas p-3 break-all">
          {address}
        </code>
        <Button onClick={() => void navigator.clipboard.writeText(address).then(() => setCopied(true))}>{t(copied ? "holdCopied" : "teamCopy")}</Button>
      </div>
    </Panel>
  );
}
