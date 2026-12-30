import { Facts, Panel } from "@marketplace/design-system";
import { api, Field, Waiting } from "@marketplace/web-core";
import { useState } from "react";
import { useTranslation } from "react-i18next";
import { useParams } from "react-router";
import { type SharedCarCheck, useCheck, useDecide } from "./api";
import { CheckHeader, type Decided, DecisionPanel, History, possible } from "./decision";
import { PartsPanel } from "./parts-panel";

export function SharedCarPage() {
  const { id = "" } = useParams();
  const { data, error, refetch } = useCheck("shared-cars", id, () => api.GET("/api/v1/admin/car-sharing/cars/{id}", { params: { path: { id } } }));
  if (!data) return <Waiting error={error} retry={refetch} own={{ NOT_FOUND: "notFoundTitle" }} />;
  return <Check key={id} car={data} />;
}

/** The papers and photos have their own page. Here only the use for Car Sharing is decided. */
function Check({ car }: { car: SharedCarCheck }) {
  const { t } = useTranslation();
  const [seats, setSeats] = useState(car.maxSharedSeats ?? car.verifiedSeats ? String(car.maxSharedSeats ?? car.verifiedSeats) : "");
  const [wrong, setWrong] = useState(false);
  const fine = /^\d{1,2}$/.test(seats) && Number(seats) >= 1 && (car.verifiedSeats === undefined || Number(seats) <= car.verifiedSeats);
  const path = { params: { path: { id: car.id } } };
  const decide = useDecide("shared-cars", car.id, ({ decision, message }: Decided) =>
    api.POST("/api/v1/admin/car-sharing/cars/{id}/decision", {
      ...path,
      body: { decision, ...(message && { message }), ...(decision === "APPROVE" && { maxSharedSeats: Number(seats) }) },
    }),
  );
  const number = (value: number | undefined) => (value === undefined ? t("ownNotYet") : String(value));
  return (
    <div className="flex flex-col gap-5">
      <CheckHeader kind="shared-cars" id={car.id} title={`${car.title}, ${car.registrationNumber}`} detail={car.owner} status={car.status} saved={decide.isSuccess} />
      <div className="grid items-start gap-5 xl:grid-cols-[2fr_1fr]">
        <div className="flex min-w-0 flex-col gap-5">
          <PartsPanel
            title={t("reviewPapers")}
            hint={t("reviewPapersFirst")}
            parts={[
              { name: t("reviewVehicle"), to: `/vehicles/${car.id}`, status: car.vehicleStatus },
              { name: `${t("shareCarOwner")}: ${car.owner}`, to: car.ownerStatus === "DRAFT" ? `/companies/${car.ownerId}` : `/car-owners/${car.ownerId}`, status: car.ownerStatus },
            ]}
          />
          <Panel title={t("ownPassengerSeats")}>
            <Facts
              rows={[
                [t("ownConfirmed"), number(car.verifiedSeats)],
                [t("reviewSharedSeats"), number(car.maxSharedSeats)],
              ]}
            />
          </Panel>
        </div>
        <div className="flex min-w-0 flex-col gap-5">
          <DecisionPanel
            key={car.status}
            options={possible(car.status)}
            error={decide.error}
            busy={decide.isPending}
            onDecide={(decided) => {
              const bad = decided.decision === "APPROVE" && !fine;
              setWrong(bad);
              if (!bad) decide.mutate(decided);
            }}
          >
            <Field
              label={t("reviewSharedSeats")}
              inputMode="numeric"
              maxLength={2}
              value={seats}
              onChange={(e) => setSeats(e.target.value)}
              error={wrong && !fine ? t("reviewErrorShared") : undefined}
            />
          </DecisionPanel>
          <History entries={car.history} />
        </div>
      </div>
    </div>
  );
}
