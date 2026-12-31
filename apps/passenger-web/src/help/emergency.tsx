import type { components } from "@marketplace/api-client";
import { Button } from "@marketplace/design-system";
import { api, useSessionStatus } from "@marketplace/web-core";
import { useMutation } from "@tanstack/react-query";
import { useState } from "react";
import { useTranslation } from "react-i18next";
import { useKeep } from "./api";

/** The first tap shows the numbers, so that nobody calls the police by accident. Calling also alerts the team, and never waits for it. */
export function Emergency({ about = {} }: { about?: components["schemas"]["EmergencyInput"] }) {
  const { t } = useTranslation();
  const [open, setOpen] = useState(false);
  const loggedIn = useSessionStatus() === "in";
  const alert = useMutation({
    mutationFn: () => api.POST("/api/v1/help/emergency", { body: about }),
    onSuccess: useKeep(),
    retry: 2,
  });
  const tell = () => {
    if (loggedIn && !alert.isPending) alert.mutate();
  };
  if (!open) {
    return (
      <button type="button" onClick={() => setOpen(true)} className="flex min-h-20 flex-col items-start justify-center rounded-2xl bg-danger px-5 py-4 text-left text-white">
        <span className="text-xl font-bold">{t("helpEmergency")}</span>
        <span>{t("helpEmergencyHelp")}</span>
      </button>
    );
  }
  const call = "flex min-h-14 items-center justify-center rounded-xl bg-danger px-4 text-center text-lg font-bold text-white";
  return (
    <section aria-label={t("helpEmergency")} className="flex flex-col gap-3 rounded-2xl border-2 border-danger bg-surface p-5">
      <h2 className="text-xl font-bold text-danger">{t("helpEmergency")}</h2>
      <a href="tel:119" onClick={tell} className={call}>
        {t("helpPolice")}
      </a>
      <a href="tel:1990" onClick={tell} className={call}>
        {t("helpAmbulance")}
      </a>
      {loggedIn && !alert.isSuccess && (
        <Button variant="outline" disabled={alert.isPending} onClick={tell}>
          {t("helpAlertOnly")}
        </Button>
      )}
      <p role="status" className="font-semibold empty:hidden">
        {alert.isSuccess ? t("helpAlerted") : alert.isError ? t("helpAlertFailed") : ""}
      </p>
      <p className="text-muted">{t("helpCallFirst")}</p>
    </section>
  );
}
