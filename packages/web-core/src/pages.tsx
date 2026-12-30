import { Button, Card, MessagePage, Status } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { useTranslation } from "react-i18next";
import { Link } from "react-router";
import { useBackendStatus } from "./backend";

export function HomePage({ welcome }: { welcome: MessageKey }) {
  const { t } = useTranslation();
  return (
    <div className="flex flex-col gap-8">
      <div className="flex max-w-2xl flex-col gap-3">
        <h1 className="text-3xl font-semibold text-balance">{t(welcome)}</h1>
        <p className="text-muted">{t("comingSoon")}</p>
      </div>
      <ServiceStatus />
    </div>
  );
}

function ServiceStatus() {
  const { t } = useTranslation();
  const { state, retry } = useBackendStatus();
  return (
    <Card className="flex max-w-2xl flex-col items-start gap-3">
      <h2 className="font-semibold">{t("serviceStatus")}</h2>
      {state === "checking" && <Status tone="pending">{t("statusChecking")}</Status>}
      {state === "online" && <Status tone="success">{t("statusOnline")}</Status>}
      {state === "offline" && (
        <>
          <Status tone="danger">{t("statusOffline")}</Status>
          <Button variant="outline" onClick={() => void retry()}>
            {t("tryAgain")}
          </Button>
        </>
      )}
    </Card>
  );
}

export function NotFoundPage() {
  const { t } = useTranslation();
  return (
    <MessagePage title={t("notFoundTitle")}>
      <p className="text-muted">{t("notFoundBody")}</p>
      <Button asChild>
        <Link to="/">{t("goHome")}</Link>
      </Button>
    </MessagePage>
  );
}

/** Shown by the router when a page crashes or cannot be loaded. */
export function ErrorPage() {
  const { t } = useTranslation();
  return (
    <MessagePage title={t("errorTitle")}>
      <p className="text-muted">{t("errorBody")}</p>
      <Button onClick={() => window.location.reload()}>{t("tryAgain")}</Button>
    </MessagePage>
  );
}
