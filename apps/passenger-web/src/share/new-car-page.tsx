import { Panel } from "@marketplace/design-system";
import { useCompany, Waiting } from "@marketplace/web-core";
import { useTranslation } from "react-i18next";
import { Navigate, useNavigate } from "react-router";
import { CarForm } from "./car-form";
import { MissingModel } from "./missing-model";
import { StepPage } from "./steps";

export function NewCarPage() {
  const { t } = useTranslation();
  const navigate = useNavigate();
  const company = useCompany();
  if (company.data === undefined) return <Waiting error={company.error} retry={company.refetch} />;
  if (!company.data) return <Navigate to="/share-your-car/about" replace />;
  return (
    <StepPage step={3} title="shareYourCar">
      <Panel title={t("ownVehicleDetails")}>
        <CarForm onDone={(id) => void navigate(`/share-your-car/cars/${id}`)} />
      </Panel>
      <MissingModel />
      <p className="text-muted">{t("shareMoreCars")}</p>
    </StepPage>
  );
}
