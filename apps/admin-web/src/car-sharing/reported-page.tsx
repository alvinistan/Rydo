import type { components } from "@marketplace/api-client";
import { Button, Card, Pill } from "@marketplace/design-system";
import { api, Failure, Field, useDates, Waiting } from "@marketplace/web-core";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { useState } from "react";
import { useTranslation } from "react-i18next";
import { Link } from "react-router";
import { sides, topics } from "../help/api";
import { linkStyle } from "./desk";

type Person = components["schemas"]["ReportedPerson"];

const ROOT = "/api/v1/admin/car-sharing/reported-people";
const errors = { FORBIDDEN: "errorAdminOnly", NOT_REPORTED: "errorNotReported", OWN_CASE: "errorOwnCase" } as const;

/** Whom people of shared cars have reported. Car owners are suspended on their own page, where their cars are. */
export function ReportedPage() {
  const { t } = useTranslation();
  const { data, error, refetch } = useQuery({ queryKey: ["reported-people"], queryFn: async ({ signal }) => (await api.GET(ROOT, { signal })).data ?? [], retry: false });
  return (
    <div className="flex max-w-4xl flex-col gap-5">
      <h1 className="text-2xl font-bold">{t("reportedTitle")}</h1>
      <p className="text-muted">{t("reportedHelp")}</p>
      {!data ? (
        <Waiting part error={error} retry={refetch} own={errors} />
      ) : data.length === 0 ? (
        <p className="text-muted">{t("reportedNone")}</p>
      ) : (
        <ul className="flex flex-col gap-3">
          {data.map((person) => (
            <li key={person.userId + person.role}>
              <PersonCard person={person} />
            </li>
          ))}
        </ul>
      )}
    </div>
  );
}

function PersonCard({ person }: { person: Person }) {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const queries = useQueryClient();
  const [asks, setAsks] = useState<"warn" | "block">();
  const [text, setText] = useState("");
  const params = { path: { userId: person.userId } };
  const change = useMutation({
    mutationFn: async (what: "warn" | "block" | "unblock") => {
      if (what === "unblock") return api.POST(`${ROOT}/{userId}/unblock`, { params });
      return what === "warn"
        ? api.POST(`${ROOT}/{userId}/warning`, { params, body: { role: person.role, text: text.trim() } })
        : api.POST(`${ROOT}/{userId}/block`, { params, body: { reason: text.trim() } });
    },
    onSuccess: () => {
      setAsks(undefined);
      setText("");
      return queries.invalidateQueries({ queryKey: ["reported-people"] });
    },
  });
  const owner = person.role === "CAR_OWNER";
  const name = person.name || person.phone || "";
  const about = (action: string) => `${action}: ${name}`;
  return (
    <Card className="flex flex-col gap-2 p-5">
      <div className="flex flex-wrap items-center justify-between gap-x-4 gap-y-2">
        <h2 className="wrap-anywhere text-lg font-bold">{name}</h2>
        <span className="flex flex-wrap gap-2">
          <Pill tone="plain">{t(sides[person.role])}</Pill>
          {person.waiting > 0 && <Pill tone="wait">{t("reportedWaiting", { count: person.waiting })}</Pill>}
          {person.blocked && <Pill tone="bad">{t(owner ? "reportedSuspended" : "reportedBlocked")}</Pill>}
        </span>
      </div>
      <p>{person.topics.map((topic) => t(topics[topic])).join(" · ")}</p>
      <p className="text-muted">
        {[t("reportedCount", { count: person.reports }), t("reportedWarnings", { count: person.warnings }), dayTime(person.lastAt)].join(" · ")}
      </p>
      {person.blockedReason && <p className="wrap-anywhere text-danger">{person.blockedReason}</p>}
      <p className="flex flex-wrap gap-x-5">
        <Link to={`/help/${person.lastReportId}`} className={linkStyle} aria-label={about(t("reportedLast"))}>
          {t("reportedLast")}
        </Link>
        {person.carOwnerId && (
          <Link to={`/car-owners/${person.carOwnerId}`} className={linkStyle} aria-label={about(t(person.blocked ? "reportedRestore" : "reportedSuspend"))}>
            {t(person.blocked ? "reportedRestore" : "reportedSuspend")}
          </Link>
        )}
      </p>
      <Failure error={change.error} own={errors} />
      {!asks ? (
        <div className="flex flex-wrap gap-3">
          <Button variant="outline" aria-label={about(t("reportedWarn"))} disabled={change.isPending} onClick={() => setAsks("warn")}>
            {t("reportedWarn")}
          </Button>
          {!owner && (
            <Button
              variant="outline"
              aria-label={about(t(person.blocked ? "reportedUnblock" : "reportedBlock"))}
              disabled={change.isPending}
              onClick={() => (person.blocked ? change.mutate("unblock") : setAsks("block"))}
            >
              {t(person.blocked ? "reportedUnblock" : "reportedBlock")}
            </Button>
          )}
        </div>
      ) : (
        <form
          className="flex flex-col gap-3"
          onSubmit={(event) => {
            event.preventDefault();
            change.mutate(asks);
          }}
        >
          <Field label={t(asks === "warn" ? "reportedWarnText" : "reportedBlockText")} maxLength={500} value={text} onChange={(event) => setText(event.target.value)} />
          <div className="flex flex-wrap gap-3">
            <Button type="submit" disabled={!text.trim() || change.isPending}>
              {t(asks === "warn" ? "reportedWarnSend" : "reportedBlock")}
            </Button>
            <Button
              variant="outline"
              onClick={() => {
                setAsks(undefined);
                setText("");
              }}
            >
              {t("ownBack")}
            </Button>
          </div>
        </form>
      )}
    </Card>
  );
}
