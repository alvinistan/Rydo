import { Button, Panel } from "@marketplace/design-system";
import { api, BankAccounts, BankForm, CheckPill, type Company, Failure, LicenceForm, useChange, Waiting } from "@marketplace/web-core";
import { useTranslation } from "react-i18next";
import { Navigate } from "react-router";
import { StepPage } from "./steps";
import { useRegistration } from "./use-registration";

export function LicencePage() {
  const { t } = useTranslation();
  const { data, error, retry, worksElsewhere } = useRegistration();
  if (!data) return <Waiting error={error} retry={retry} />;
  const { company, driver, vehicles } = data;
  if (!company) return <Navigate to="/share-your-car/about" replace />;
  const car = vehicles[0];
  const waiting = company.bankAccounts.some((account) => account.status === "PENDING");
  const next = car ? `/share-your-car/cars/${car.id}` : "/share-your-car/cars/new";
  return (
    <StepPage step={2} title="shareLicence" next={{ to: next, label: "shareNextCar" }}>
      <Panel title={t("shareDrivingLicence")} action={driver && <CheckPill status={driver.verificationStatus} />}>
        <p className="text-muted">{t("sharePhotoHint")}</p>
        {driver ? <LicenceForm profile={driver} sentLater /> : <IDrive company={company} taken={worksElsewhere} />}
      </Panel>
      <h2 className="text-xl font-bold">{t("ownBank")}</h2>
      <BankAccounts accounts={company.bankAccounts} />
      {!waiting && <BankForm company={company} />}
    </StepPage>
  );
}

/** For owners who are not yet a driver of their own cars. */
function IDrive({ company, taken }: { company: Company; taken: boolean }) {
  const { t } = useTranslation();
  const add = useChange(() => api.POST("/api/v1/drivers", { body: { fullName: company.fullName, phone: company.phone } }));
  if (taken) return <p className="font-medium text-danger">{t("errorDriverTaken")}</p>;
  return (
    <>
      <Failure error={add.error} own={{ DRIVER_HAS_COMPANY: "errorDriverTaken" }} />
      <Button variant="outline" className="self-start" disabled={add.isPending} onClick={() => add.mutate()}>
        {t("ownIDrive")}
      </Button>
    </>
  );
}
