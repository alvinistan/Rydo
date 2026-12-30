import { Panel, Pill } from "@marketplace/design-system";
import { CheckPill, useDates, Waiting } from "@marketplace/web-core";
import { useTranslation } from "react-i18next";
import { Link } from "react-router";
import { type CheckKind, type Item, useItems, waits } from "./api";
import { MissingModels } from "./missing-models";
import { names } from "./dashboard-page";

/** What waits for a check, the oldest first, and below it what was checked before. */
export function ListPage({ kind }: { kind: CheckKind }) {
  const { t } = useTranslation();
  const { data, error, refetch } = useItems(kind);
  if (!data) return <Waiting error={error} retry={refetch} own={{ FORBIDDEN: "errorAdminOnly" }} />;
  const waiting = data.filter(waits);
  const decided = data.filter((item) => !waits(item));
  return (
    <div className="flex max-w-4xl flex-col gap-5">
      <h1 className="text-2xl font-bold">{t(names[kind])}</h1>
      {kind === "shared-cars" && <MissingModels />}
      <Panel title={t("reviewWaits")}>
        {waiting.length === 0 ? <p className="text-muted">{t("reviewNoneWaiting")}</p> : <Items kind={kind} items={waiting} />}
      </Panel>
      {decided.length > 0 && (
        <Panel title={t("reviewDecided")}>
          <Items kind={kind} items={decided} />
        </Panel>
      )}
    </div>
  );
}

function Items({ kind, items }: { kind: CheckKind; items: Item[] }) {
  const { t } = useTranslation();
  const { dayOf } = useDates();
  return (
    <ul className="flex flex-col divide-y divide-line">
      {items.map((item) => (
        <li key={item.id} className="flex flex-wrap items-center justify-between gap-x-4 gap-y-1 py-3 first:pt-0 last:pb-0">
          <div className="flex min-w-0 flex-1 basis-56 flex-col">
            <Link to={`/${kind}/${item.id}`} className="inline-flex min-h-11 items-center self-start font-semibold text-blue-dark underline">
              {item.title}
            </Link>
            <span className="text-sm text-muted">
              {[item.detail, item.sentAt && t("reviewSent", { date: dayOf(item.sentAt) })].filter(Boolean).join(" · ")}
            </span>
          </div>
          {item.renewal ? <Pill tone="wait">{t("reviewNewPapers")}</Pill> : <CheckPill status={item.status} />}
        </li>
      ))}
    </ul>
  );
}
