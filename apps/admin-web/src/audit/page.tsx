import type { components } from "@marketplace/api-client";
import { Button, Panel } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { api, Failure, Field, saveFile, useDates, Waiting } from "@marketplace/web-core";
import { keepPreviousData, useInfiniteQuery, useMutation } from "@tanstack/react-query";
import { useDeferredValue, useState } from "react";
import { useTranslation } from "react-i18next";
import { actionName, changes, typeName } from "./names";

type Entry = components["schemas"]["AuditEntry"];
type Group = components["schemas"]["AuditGroup"];

const errors = { FORBIDDEN: "errorAdminOnly" } as const;

const groups = {
  BANK_ACCOUNTS: "adminBankAccounts",
  CHECKS: "auditGroupChecks",
  MONEY: "auditGroupMoney",
  TRIPS: "auditGroupTrips",
  SETTINGS: "auditGroupSettings",
  PEOPLE: "auditGroupPeople",
} as const satisfies Record<Group, MessageKey>;

export function AuditPage() {
  const { t } = useTranslation();
  const { today } = useDates();
  const [text, setText] = useState("");
  const [from, setFrom] = useState("");
  const [to, setTo] = useState("");
  const [group, setGroup] = useState<Group | "">("");
  const searched = useDeferredValue(text.trim());
  const query = { ...(searched && { text: searched }), ...(from && { from }), ...(to && { to }), ...(group && { group }) };
  const log = useInfiniteQuery({
    queryKey: ["audit-log", query],
    queryFn: async ({ pageParam, signal }) => {
      const { data } = await api.GET("/api/v1/admin/audit-log", { params: { query: { ...query, ...(pageParam && { before: pageParam }) } }, signal });
      return data ?? { entries: [] };
    },
    initialPageParam: "",
    getNextPageParam: (page: components["schemas"]["AuditPage"]) => page.next,
    placeholderData: keepPreviousData,
    retry: false,
  });
  const download = useMutation({
    mutationFn: async () => {
      const { data } = await api.GET("/api/v1/admin/audit-log/file", { params: { query }, parseAs: "blob" });
      if (data instanceof Blob) saveFile(data, `audit-log-${today}.csv`);
    },
  });
  const entries = log.data?.pages.flatMap((page) => page.entries);
  return (
    <div className="flex max-w-6xl flex-col gap-5">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <h1 className="text-2xl font-bold">{t("adminAudit")}</h1>
        <Button variant="outline" disabled={download.isPending || !entries?.length} onClick={() => download.mutate()}>
          {t("auditDownload")}
        </Button>
      </div>
      <Failure error={download.error} own={errors} />
      <search className="grid gap-3 sm:grid-cols-2 xl:grid-cols-[2fr_1fr_1fr_1fr]">
        <Field type="search" label={t("auditSearch")} maxLength={100} value={text} onChange={(event) => setText(event.target.value)} />
        <Field type="date" label={t("auditFrom")} max={to || today} value={from} onChange={(event) => setFrom(event.target.value)} />
        <Field type="date" label={t("auditTo")} min={from} max={today} value={to} onChange={(event) => setTo(event.target.value)} />
        <Field label={t("auditGroup")}>
          {(props) => (
            <select {...props} className="min-h-12 w-full rounded-xl border border-line bg-surface px-3" value={group} onChange={(event) => setGroup(event.target.value as Group | "")}>
              <option value="">{t("auditAll")}</option>
              {Object.entries(groups).map(([value, name]) => (
                <option key={value} value={value}>
                  {t(name)}
                </option>
              ))}
            </select>
          )}
        </Field>
      </search>
      {!entries ? (
        <Waiting part error={log.error} retry={log.refetch} own={errors} />
      ) : (
        <Panel title={t("auditNewest")}>
          {entries.length === 0 ? <p className="text-muted">{t("auditNone")}</p> : <Entries entries={entries} />}
          <Failure error={log.error} own={errors} />
          {log.hasNextPage && (
            <Button variant="outline" className="self-start" disabled={log.isFetchingNextPage} onClick={() => void log.fetchNextPage()}>
              {t("auditMore")}
            </Button>
          )}
        </Panel>
      )}
      <p className="text-muted">{t("auditFixed")}</p>
    </div>
  );
}

/** A table on a wide screen, and on a phone one block for each entry. */
function Entries({ entries }: { entries: Entry[] }) {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const head: MessageKey[] = ["auditWhen", "auditWho", "auditWhat", "auditWhy"];
  const cell = "block py-1 align-top lg:table-cell lg:px-3 lg:py-3";
  return (
    <table className="block w-full lg:table lg:table-fixed">
      <thead className="sr-only text-sm text-muted lg:not-sr-only lg:table-header-group">
        <tr>
          {head.map((name, index) => (
            <th key={name} scope="col" className={`px-3 py-2 text-left font-semibold ${["w-[18%]", "w-[18%]", "w-[38%]", "w-[26%]"][index]}`}>
              {t(name)}
            </th>
          ))}
        </tr>
      </thead>
      <tbody className="block lg:table-row-group">
        {entries.map((entry) => (
          <tr key={entry.id} className="block border-t border-line py-3 lg:table-row lg:py-0">
            <td className={`${cell} text-sm text-muted lg:text-base`}>{dayTime(entry.at)}</td>
            <td className={`${cell} break-words`}>{entry.actor ?? t("auditSystem")}</td>
            <td className={`${cell} break-words`}>
              <What entry={entry} />
            </td>
            <td className={`${cell} break-words`}>{entry.reason}</td>
          </tr>
        ))}
      </tbody>
    </table>
  );
}

function What({ entry }: { entry: Entry }) {
  const { t } = useTranslation();
  const lines = changes(entry.before, entry.after);
  return (
    <>
      <span className="font-semibold">{[typeName(t, entry.type), entry.name].filter(Boolean).join(" ")}</span>
      <span className="block">{actionName(t, entry.action)}</span>
      {lines.length > 0 && (
        <details>
          <summary className="flex min-h-11 cursor-pointer items-center text-sm font-semibold text-blue-dark underline">{t("auditDetails")}</summary>
          <dl className="flex flex-col gap-2 text-sm">
            {lines.map((line) => (
              <div key={line.key}>
                <dt className="font-semibold">{line.key}</dt>
                {line.before && <dd className="break-words text-muted">{`${t("auditBefore")}: ${line.before}`}</dd>}
                {line.after && <dd className="break-words">{`${t("auditAfter")}: ${line.after}`}</dd>}
              </div>
            ))}
          </dl>
        </details>
      )}
    </>
  );
}
