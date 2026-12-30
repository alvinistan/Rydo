import { Button, MessagePage } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import type { ReactElement } from "react";
import { useTranslation } from "react-i18next";
import { Navigate, useLocation } from "react-router";
import { errorText } from "./errors";
import { useSessionStatus } from "./session";

/** A page only for people who are logged in. The server checks every request too. */
export function Private({ children }: { children: ReactElement }) {
  const { t } = useTranslation();
  const session = useSessionStatus();
  const { pathname, search } = useLocation();
  if (session === "checking") return <MessagePage title={t("loading")} />;
  return session === "in" ? children : <Navigate to="/login" replace state={{ next: pathname + search }} />;
}

type WaitingProps = { error?: unknown; retry: () => unknown; own?: Record<string, MessageKey>; part?: boolean };

/** In place of a page while its data is loading or could not be loaded. With `part`, in place of one part of a page that has its own heading. */
export function Waiting({ error, retry, own, part }: WaitingProps) {
  const { t } = useTranslation();
  if (part) {
    return (
      <div className="flex flex-col items-start gap-3">
        <p className="text-muted">{t(error ? errorText(error, own) : "loading")}</p>
        {Boolean(error) && <Button onClick={() => void retry()}>{t("tryAgain")}</Button>}
      </div>
    );
  }
  if (!error) return <MessagePage title={t("loading")} />;
  return (
    <MessagePage title={t("errorTitle")}>
      <p className="text-muted">{t(errorText(error, own))}</p>
      <Button onClick={() => void retry()}>{t("tryAgain")}</Button>
    </MessagePage>
  );
}

export function Failure({ error, own }: { error: unknown; own?: Record<string, MessageKey> }) {
  const { t } = useTranslation();
  return error ? (
    <p role="alert" className="font-medium text-danger">
      {t(errorText(error, own))}
    </p>
  ) : null;
}
