import { Panel, Pill } from "@marketplace/design-system";
import { CheckPill } from "@marketplace/web-core";
import { useTranslation } from "react-i18next";
import { Link } from "react-router";

export interface Part {
  name: string;
  to: string;
  /** Missing when the person has not sent it. */
  status: string | undefined;
}

/** Papers that are checked on their own pages, before the decision here. */
export function PartsPanel({ title, parts, hint }: { title: string; parts: Part[]; hint?: string }) {
  const { t } = useTranslation();
  return (
    <Panel title={title}>
      {hint && <p className="text-muted">{hint}</p>}
      {parts.map(({ name, to, status }) => (
        <div key={to + name} className="flex flex-wrap items-center justify-between gap-x-4">
          <Link to={to} className="inline-flex min-h-11 items-center font-semibold text-blue-dark underline">
            {name}
          </Link>
          {status ? <CheckPill status={status} /> : <Pill tone="plain">{t("reviewNotSent")}</Pill>}
        </div>
      ))}
    </Panel>
  );
}
