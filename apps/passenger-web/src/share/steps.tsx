import { Button } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import type { ReactNode } from "react";
import { useTranslation } from "react-i18next";
import { Link } from "react-router";

/** One of the four steps of the registration, with the way to the next one. */
export function StepPage({
  step,
  title,
  next,
  children,
}: {
  step: number;
  title: MessageKey;
  next?: { to: string; label: MessageKey } | undefined;
  children: ReactNode;
}) {
  const { t } = useTranslation();
  return (
    <div className="flex max-w-3xl flex-col gap-5">
      <Link to="/share-your-car" className="inline-flex min-h-11 items-center self-start text-blue-dark underline">
        {t("shareStatus")}
      </Link>
      <div className="flex flex-col gap-2">
        <p className="text-muted">{t("shareStep", { step: String(step) })}</p>
        <div aria-hidden className="flex gap-1.5">
          {[1, 2, 3, 4].map((n) => (
            <span key={n} className={`h-1.5 flex-1 rounded-full ${n <= step ? "bg-blue" : "bg-line"}`} />
          ))}
        </div>
        <h1 className="text-2xl font-bold">{t(title)}</h1>
      </div>
      {children}
      {next && (
        <Button asChild className="self-start">
          <Link to={next.to}>{t(next.label)}</Link>
        </Button>
      )}
    </div>
  );
}
