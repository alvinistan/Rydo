import type { components } from "@marketplace/api-client";
import { cn, inputStyle } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { Field } from "@marketplace/web-core";
import { type ReactNode, useDeferredValue, useState } from "react";
import { useTranslation } from "react-i18next";

export type Period = components["schemas"]["CarTripPeriod"];

/** The server sends no more than this. */
const MOST = 200;

const periods = { PLANNED: "deskPlanned", UNDERWAY: "deskUnderway", ENDED: "deskEnded" } as const satisfies Record<Period, MessageKey>;

export const linkStyle = "inline-flex min-h-11 items-center font-semibold text-blue-dark underline";

export function useSearch() {
  const [period, setPeriod] = useState<Period>("PLANNED");
  const [text, setText] = useState("");
  return { period, setPeriod, text, setText, query: { period, text: useDeferredValue(text.trim()) } };
}

export function Search({ search, label }: { search: ReturnType<typeof useSearch>; label: MessageKey }) {
  const { t } = useTranslation();
  return (
    <search className="grid gap-3 sm:grid-cols-[2fr_1fr]">
      <Field type="search" label={t(label)} maxLength={100} value={search.text} onChange={(event) => search.setText(event.target.value)} />
      <Field label={t("deskWhen")}>
        {(props) => (
          <select {...props} className={cn(inputStyle, "min-h-12 w-full")} value={search.period} onChange={(event) => search.setPeriod(event.target.value as Period)}>
            {Object.entries(periods).map(([value, name]) => (
              <option key={value} value={value}>
                {t(name)}
              </option>
            ))}
          </select>
        )}
      </Field>
    </search>
  );
}

/** Rows with what matters first, so that they also fit a phone. */
export function Rows<T extends { id: string }>({ rows, children }: { rows: T[]; children: (row: T) => ReactNode }) {
  const { t } = useTranslation();
  if (rows.length === 0) return <p className="text-muted">{t("deskNone")}</p>;
  return (
    <>
      <ul className="flex flex-col gap-3">
        {rows.map((row) => (
          <li key={row.id}>{children(row)}</li>
        ))}
      </ul>
      {rows.length >= MOST && <p className="text-muted">{t("deskMost", { count: MOST })}</p>}
    </>
  );
}
