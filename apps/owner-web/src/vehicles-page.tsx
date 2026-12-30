import { Card, Panel, Pill } from "@marketplace/design-system";
import { CheckPill, Waiting } from "@marketplace/web-core";
import { useTranslation } from "react-i18next";
import { Link, useNavigate } from "react-router";
import { useCompany, useVehicles, type Vehicle } from "./api";
import { NoCompany } from "./no-company";
import { VehicleForm } from "./vehicle-form";

export function VehiclesPage() {
  const { t } = useTranslation();
  const navigate = useNavigate();
  const company = useCompany();
  const vehicles = useVehicles(Boolean(company.data));
  if (company.data === null) return <NoCompany />;
  if (!vehicles.data) return <Waiting error={company.error ?? vehicles.error} retry={() => (company.data ? vehicles.refetch() : company.refetch())} />;
  return (
    <div className="flex flex-col gap-5">
      <h1 className="text-2xl font-bold">{t("ownVehicles")}</h1>
      {vehicles.data.length === 0 && <p className="text-muted">{t("ownVehicleNone")}</p>}
      <ul className="grid gap-4 sm:grid-cols-2 xl:grid-cols-3">
        {vehicles.data.map((vehicle) => (
          <VehicleCard key={vehicle.id} vehicle={vehicle} />
        ))}
      </ul>
      <Panel title={t("ownVehicleAdd")}>
        <VehicleForm onDone={(id) => void navigate(`/vehicles/${id}`)} />
      </Panel>
    </div>
  );
}

function VehicleCard({ vehicle }: { vehicle: Vehicle }) {
  const { t } = useTranslation();
  const driver = vehicle.drivers.find((d) => d.role === "PRIMARY" && d.current);
  return (
    <Card className="p-0">
      <li className="list-none">
        <Link to={`/vehicles/${vehicle.id}`} className="flex flex-col gap-1.5 rounded-2xl p-5">
          <span className="flex flex-wrap items-center justify-between gap-2">
            <span className="text-lg font-bold">{vehicle.registrationNumber}</span>
            <VehiclePill vehicle={vehicle} />
          </span>
          <span className="font-semibold">{vehicle.title}</span>
          <span className="text-muted">{vehicle.verifiedSeats ? t("ownSeatsVerified", { count: vehicle.verifiedSeats }) : t("ownSeatsNotVerified")}</span>
          <span className="text-muted">{driver ? t("ownDriverIs", { name: driver.name }) : t("ownNoDriver")}</span>
        </Link>
      </li>
    </Card>
  );
}

export function VehiclePill({ vehicle }: { vehicle: Vehicle }) {
  const { t } = useTranslation();
  if (vehicle.operatingStatus === "SUSPENDED") return <CheckPill status="SUSPENDED" />;
  if (vehicle.verificationStatus === "VERIFIED" && !vehicle.canTravel) return <Pill tone="bad">{t("ownNotInUse")}</Pill>;
  return <CheckPill status={vehicle.verificationStatus} />;
}
