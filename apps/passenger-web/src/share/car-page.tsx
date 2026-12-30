import { Button, Facts, Panel } from "@marketplace/design-system";
import { isOpen } from "@marketplace/shared-types";
import { api, fileBody, Message, PaperRow, useChange, useVehicle, type Vehicle, VehiclePhotos, Waiting } from "@marketplace/web-core";
import { useState } from "react";
import { useTranslation } from "react-i18next";
import { useParams } from "react-router";
import { CarForm } from "./car-form";
import { StepPage } from "./steps";

const papers = [["REGISTRATION", false], ["INSURANCE", true], ["REVENUE_LICENCE", true]] as const;

export function CarPage() {
  const { id = "" } = useParams();
  const car = useVehicle(id);
  if (!car.data) return <Waiting error={car.error} retry={car.refetch} own={{ VEHICLE_NOT_FOUND: "notFoundTitle", NO_COMPANY: "notFoundTitle" }} />;
  return <Page car={car.data} />;
}

function Page({ car }: { car: Vehicle }) {
  const { t } = useTranslation();
  const [editing, setEditing] = useState(false);
  const send = useChange(({ type, file, expiresOn }: { type: (typeof papers)[number][0]; file: File; expiresOn: string | undefined }) =>
    api.POST("/api/v1/vehicles/{id}/documents", { params: { path: { id: car.id }, query: { type, ...(expiresOn && { expiresOn }) } }, ...fileBody(file) }),
  );
  const suspended = car.operatingStatus === "SUSPENDED";
  const open = isOpen(car.verificationStatus) && !suspended;
  return (
    <StepPage step={3} title="shareYourCar" next={suspended ? undefined : { to: `/share-your-car/cars/${car.id}/features`, label: "shareNextFeatures" }}>
      {car.message && <Message text={car.message} />}
      <Panel
        title={`${car.title}, ${car.registrationNumber}`}
        action={
          open &&
          !editing && (
            <Button variant="outline" onClick={() => setEditing(true)}>
              {t("ownEdit")}
            </Button>
          )
        }
      >
        {editing ? (
          <CarForm car={car} onDone={() => setEditing(false)} />
        ) : (
          <Facts
            rows={[
              [t("ownYear"), String(car.manufactureYear)],
              [t("shareSeats"), String(car.declaredSeats + 1)],
            ]}
          />
        )}
      </Panel>
      <Panel title={t("ownVehiclePapers")}>
        {papers.map(([type, ends]) => (
          <PaperRow
            key={type}
            type={type}
            papers={car.documents}
            ends={ends}
            locked={suspended || car.verificationStatus === "PENDING"}
            send={(file, expiresOn) => send.mutateAsync({ type, file, expiresOn })}
          />
        ))}
      </Panel>
      <VehiclePhotos vehicle={car} locked={!open} />
    </StepPage>
  );
}
