import { Panel, Pill } from "@marketplace/design-system";
import { CheckPill, Field, useDates, Waiting } from "@marketplace/web-core";
import { useState } from "react";
import { useTranslation } from "react-i18next";
import { Link } from "react-router";
import { type CheckKind, type Item, useItems, waits } from "./api";
import { MissingModels } from "./missing-models";
import { names } from "./dashboard-page";

const states = { PENDING: "checkPending", VERIFIED: "checkVerified", MORE_INFO: "checkMoreInfo", REJECTED: "checkRejected", SUSPENDED: "checkSuspended" } as const;

/** What waits for a check, the oldest first, and below it what was checked before. */
export function ListPage({ kind }: { kind: CheckKind }) {
  const { t } = useTranslation();
  const { data, error, refetch } = useItems(kind);
  const companies = kind === "companies";
  const vans = useItems("vehicles", companies);
  const drivers = useItems("drivers", companies);
  const [text, setText] = useState("");
  const [state, setState] = useState("");
  if (!data) return <Waiting error={error} retry={refetch} own={{ FORBIDDEN: "errorAdminOnly" }} />;
  const wanted = text.trim().toLowerCase();
  const found = data.filter(
    (item) => `${item.title} ${item.detail}`.toLowerCase().includes(wanted) && (!state || (state === "ENDING" ? item.paperEnds : item.status === state)),
  );
  const waiting = found.filter(waits);
  const decided = found.filter((item) => !waits(item));
  const has = (item: Item) => {
    const of = (list: Item[]) => list.filter((one) => one.companyId === item.id).length;
    return companies && vans.data && drivers.data ? t("listHas", { vans: of(vans.data), drivers: of(drivers.data) }) : undefined;
  };
  const searching = Boolean(wanted || state);
  return (
    <div className="flex max-w-4xl flex-col gap-5">
      <h1 className="text-2xl font-bold">{t(names[kind])}</h1>
      <search className="grid gap-3 sm:grid-cols-[2fr_1fr]">
        <Field type="search" label={t("listFind")} maxLength={100} value={text} onChange={(event) => setText(event.target.value)} />
        <Field label={t("listState")}>
          {(props) => (
            <select {...props} value={state} onChange={(event) => setState(event.target.value)}>
              <option value="">{t("listStateAll")}</option>
              {Object.entries(states).map(([value, label]) => (
                <option key={value} value={value}>
                  {t(label)}
                </option>
              ))}
              {kind === "vehicles" && <option value="ENDING">{t("listStateEnding")}</option>}
            </select>
          )}
        </Field>
      </search>
      {kind === "shared-cars" && <MissingModels />}
      {searching && found.length === 0 && <p>{t("listNone")}</p>}
      {(waiting.length > 0 || !searching) && (
        <Panel title={t("reviewWaits")}>
          {waiting.length === 0 ? <p className="text-muted">{t("reviewNoneWaiting")}</p> : <Items kind={kind} items={waiting} has={has} />}
        </Panel>
      )}
      {decided.length > 0 && (
        <Panel title={t("reviewDecided")}>
          <Items kind={kind} items={decided} has={has} />
        </Panel>
      )}
    </div>
  );
}

function Items({ kind, items, has }: { kind: CheckKind; items: Item[]; has: (item: Item) => string | undefined }) {
  const { t } = useTranslation();
  const { day, dayOf } = useDates();
  return (
    <ul className="flex flex-col divide-y divide-line">
      {items.map((item) => (
        <li key={item.id} className="flex flex-wrap items-center justify-between gap-x-4 gap-y-1 py-3 first:pt-0 last:pb-0">
          <div className="flex min-w-0 flex-1 basis-56 flex-col">
            <Link to={`/${kind}/${item.id}`} className="inline-flex min-h-11 items-center self-start font-semibold text-blue-dark underline">
              {item.title}
            </Link>
            <span className="text-sm text-muted">
              {[item.detail, has(item), item.sentAt && t("reviewSent", { date: dayOf(item.sentAt) })].filter(Boolean).join(" · ")}
            </span>
          </div>
          {item.paperEnds && <Pill tone="wait">{t("listEnds", { date: day(item.paperEnds) })}</Pill>}
          {item.renewal ? <Pill tone="wait">{t("reviewNewPapers")}</Pill> : <CheckPill status={item.status} />}
        </li>
      ))}
    </ul>
  );
}
