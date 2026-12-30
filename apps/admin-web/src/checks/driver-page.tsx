import { Facts, Panel } from "@marketplace/design-system";
import { api, Field, useDates, Waiting } from "@marketplace/web-core";
import { useState } from "react";
import { useTranslation } from "react-i18next";
import { useParams } from "react-router";
import { type DriverCheck, useCheck, useDecide } from "./api";
import { CheckHeader, type Decided, DecisionPanel, History, Papers, possible } from "./decision";

export function DriverPage() {
  const { id = "" } = useParams();
  const { data, error, refetch } = useCheck("drivers", id, () => api.GET("/api/v1/admin/drivers/{id}", { params: { path: { id } } }));
  if (!data) return <Waiting error={error} retry={refetch} own={{ DRIVER_NOT_FOUND: "notFoundTitle" }} />;
  return <Check key={id} driver={data} />;
}

function Check({ driver }: { driver: DriverCheck }) {
  const { t } = useTranslation();
  const { day, today } = useDates();
  const [classes, setClasses] = useState(driver.licenceClass ?? "");
  // Empty on purpose: the admin reads the date from the licence.
  const [ends, setEnds] = useState("");
  const [wrong, setWrong] = useState(false);
  const waiting = driver.documents.filter((paper) => paper.status === "PENDING");
  const decide = useDecide("drivers", driver.id, (decided: Decided) =>
    api.POST("/api/v1/admin/drivers/{id}/decision", {
      params: { path: { id: driver.id } },
      body: {
        ...decided,
        ...(decided.decision === "APPROVE" && { acceptedDocuments: waiting.map((paper) => paper.id), licenceClass: classes.trim(), licenceExpiresOn: ends }),
      },
    }),
  );
  const fine = classes.trim() !== "" && ends >= today;
  const status = driver.state === "SUSPENDED" ? "SUSPENDED" : driver.verificationStatus;
  const sentEnd = driver.documents.find((paper) => paper.type === "LICENCE_FRONT")?.expiresOn;
  return (
    <div className="flex flex-col gap-5">
      <CheckHeader kind="drivers" id={driver.id} title={driver.fullName} detail={`${driver.company}, ${driver.phone}`} status={status} saved={decide.isSuccess} />
      <div className="grid items-start gap-5 xl:grid-cols-[2fr_1fr]">
        <div className="flex min-w-0 flex-col gap-5">
          <Papers
            papers={driver.documents}
            open={(documentId) =>
              api.GET("/api/v1/admin/drivers/{id}/documents/{documentId}", { params: { path: { id: driver.id, documentId } }, parseAs: "blob" })
            }
          />
        </div>
        <div className="flex min-w-0 flex-col gap-5">
          <Panel title={t("reviewCompare")}>
            <Facts
              rows={[
                [t("fullName"), driver.fullName],
                [t("licenceNumber"), driver.licenceNumber],
                [t("reviewLicenceEnds"), sentEnd && day(sentEnd)],
                [t("reviewLicenceClass"), driver.licenceClass],
              ]}
            />
          </Panel>
          <DecisionPanel
            key={status}
            options={driver.state === "INACTIVE" ? [] : possible(status, driver.renewal)}
            papers={driver.renewal ? waiting : driver.documents}
            error={decide.error}
            busy={decide.isPending}
            onDecide={(decided) => {
              const bad = decided.decision === "APPROVE" && !fine;
              setWrong(bad);
              if (!bad) decide.mutate(decided);
            }}
          >
            <Field label={t("reviewLicenceClass")} maxLength={60} value={classes} onChange={(e) => setClasses(e.target.value)} />
            <Field
              label={t("reviewLicenceEnds")}
              type="date"
              min={today}
              value={ends}
              onChange={(e) => setEnds(e.target.value)}
              error={wrong && !fine ? t("reviewErrorLicence") : undefined}
            />
          </DecisionPanel>
          <History entries={driver.history} />
        </div>
      </div>
    </div>
  );
}
