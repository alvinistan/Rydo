import { Card, cn } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import type { ReactNode } from "react";
import { useTranslation } from "react-i18next";

export function Panel({ title, note, action, children }: { title: string; note?: string; action?: ReactNode; children: ReactNode }) {
  return (
    <Card className="overflow-hidden p-0">
      <div className="flex flex-wrap items-center justify-between gap-2 border-b border-line px-4 py-3">
        <div>
          <h2 className="text-lg font-bold">{title}</h2>
          {note && <p className="text-sm text-muted">{note}</p>}
        </div>
        {action}
      </div>
      {children}
    </Card>
  );
}

export interface Row {
  key: string;
  cells: ReactNode[];
  edit: ReactNode;
}

export function Table({ head, rows }: { head: MessageKey[]; rows: Row[] }) {
  const { t } = useTranslation();
  const cell = "border-b border-line px-4 py-2 text-left align-middle";
  return (
    <div className="relative overflow-x-auto">
      <table className="w-full min-w-2xl table-fixed border-collapse">
        <thead className="bg-canvas text-sm text-muted">
          <tr>
            {head.map((label) => (
              <th key={label} scope="col" className={cn(cell, "font-semibold")}>
                {t(label)}
              </th>
            ))}
            <th scope="col" className={cn(cell, "w-32")}>
              <span className="sr-only">{t("actionEdit")}</span>
            </th>
          </tr>
        </thead>
        <tbody>
          {rows.map((row) => (
            <tr key={row.key}>
              {row.cells.map((content, index) => (
                <td key={head[index]} className={cell}>
                  {content}
                </td>
              ))}
              <td className={cn(cell, "text-right")}>{row.edit}</td>
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  );
}

export function EditButton({ name, onClick }: { name: string; onClick: () => void }) {
  const { t } = useTranslation();
  return (
    <button
      type="button"
      onClick={onClick}
      aria-label={`${t("actionEdit")}: ${name}`}
      className="min-h-11 cursor-pointer px-2 font-medium text-blue-dark underline"
    >
      {t("actionEdit")}
    </button>
  );
}

export function InUse({ active }: { active: boolean }) {
  const { t } = useTranslation();
  return <span className={active ? "text-green-text" : "font-semibold text-orange-text"}>{t(active ? "statusInUse" : "statusOff")}</span>;
}
