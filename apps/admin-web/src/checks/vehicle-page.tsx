import { Facts, Panel } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { api, Field, PrivateFile, SeatPlan, templateNames, useDates, vanPlan, Waiting } from "@marketplace/web-core";
import { useState } from "react";
import { useTranslation } from "react-i18next";
import { useParams } from "react-router";
import { useCheck, useDecide, type VehicleCheck } from "./api";
import { CheckHeader, type Decided, DecisionPanel, History, Papers, possible } from "./decision";

const views = {
  FRONT: "viewFront",
  BACK: "viewBack",
  LEFT: "viewLeft",
  RIGHT: "viewRight",
  INSIDE_FRONT: "viewInsideFront",
  INSIDE_SEATS: "viewInsideSeats",
} as const satisfies Record<VehicleCheck["vehicle"]["photos"][number], MessageKey>;

export function VehiclePage() {
  const { id = "" } = useParams();
  const { data, error, refetch } = useCheck("vehicles", id, () => api.GET("/api/v1/admin/vehicles/{id}", { params: { path: { id } } }));
  if (!data) return <Waiting error={error} retry={refetch} own={{ VEHICLE_NOT_FOUND: "notFoundTitle" }} />;
  return <Check key={id} check={data} />;
}

function Check({ check }: { check: VehicleCheck }) {
  const { t } = useTranslation();
  const { vehicle } = check;
  const [printed, setPrinted] = useState("");
  const [countsDriver, setCountsDriver] = useState(false);
  const [confirmed, setConfirmed] = useState("");
  const [wrong, setWrong] = useState(false);
  const path = { params: { path: { id: vehicle.id } } };
  const waiting = vehicle.documents.filter((paper) => paper.status === "PENDING");
  const decide = useDecide("vehicles", vehicle.id, (decided: Decided) =>
    api.POST("/api/v1/admin/vehicles/{id}/decision", {
      ...path,
      body: {
        ...decided,
        ...(decided.decision === "APPROVE" && {
          acceptedDocuments: waiting.map((paper) => paper.id),
          ...(!vehicle.renewal && { printedSeats: Number(printed), printedNumberCountsDriver: countsDriver, verifiedSeats: Number(confirmed) }),
        }),
      },
    }),
  );
  const onRegistration = Number(printed) - (countsDriver ? 1 : 0);
  const seatsFine = /^\d{1,2}$/.test(printed) && /^\d{1,2}$/.test(confirmed) && Number(confirmed) >= 1 && Number(confirmed) <= onRegistration;
  const status = vehicle.operatingStatus === "SUSPENDED" ? "SUSPENDED" : vehicle.verificationStatus;
  const number = (seats: number | undefined) => (seats === undefined ? t("ownNotYet") : String(seats));
  return (
    <div className="flex flex-col gap-5">
      <CheckHeader kind="vehicles" id={vehicle.id} title={`${vehicle.title}, ${vehicle.registrationNumber}`} detail={check.company} status={status} saved={decide.isSuccess} />
      <div className="grid items-start gap-5 xl:grid-cols-[2fr_1fr]">
        <div className="flex min-w-0 flex-col gap-5">
          <Papers
            papers={vehicle.documents}
            open={(documentId) =>
              api.GET("/api/v1/admin/vehicles/{id}/documents/{documentId}", { params: { path: { id: vehicle.id, documentId } }, parseAs: "blob" })
            }
          />
          <Panel title={t("ownPhotos")}>
            <div className="grid gap-5 sm:grid-cols-2">
              {vehicle.photos.map((view) => (
                <div key={view} className="flex min-w-0 flex-col gap-2">
                  <span className="font-semibold">{t(views[view])}</span>
                  <PrivateFile
                    id={view}
                    alt={t(views[view])}
                    className="h-44"
                    load={() => api.GET("/api/v1/admin/vehicles/{id}/images/{view}", { params: { path: { id: vehicle.id, view } }, parseAs: "blob" })}
                  />
                </div>
              ))}
            </div>
          </Panel>
        </div>
        <div className="flex min-w-0 flex-col gap-5">
          <Panel title={t("reviewCompare")}>
            <Facts
              rows={[
                [t("ownPlate"), vehicle.registrationNumber],
                [t("ownVariant"), [vehicle.modelCode, vehicle.variant].filter(Boolean).join(", ")],
                [t("ownYear"), String(vehicle.manufactureYear)],
                [t("ownAc"), t(vehicle.airConditioned ? "yes" : "no")],
              ]}
            />
          </Panel>
          <Panel title={t("reviewSeatsTitle")}>
            <Facts
              rows={[
                [t("ownDeclared"), String(vehicle.declaredSeats)],
                [t("ownOnRegistration"), number(vehicle.documentSeats)],
                [t("ownConfirmed"), number(vehicle.verifiedSeats)],
              ]}
            />
            <p className="rounded-xl bg-orange/10 p-3 text-orange-text">{t("reviewSeatsNote")}</p>
          </Panel>
          <Layouts check={check} />
          <DecisionPanel
            key={status}
            options={vehicle.operatingStatus === "RETIRED" ? [] : possible(status, vehicle.renewal)}
            papers={vehicle.renewal ? waiting : vehicle.documents}
            error={decide.error}
            busy={decide.isPending}
            onDecide={(decided) => {
              const bad = decided.decision === "APPROVE" && !vehicle.renewal && !seatsFine;
              setWrong(bad);
              if (!bad) decide.mutate(decided);
            }}
          >
            {!vehicle.renewal && (
              <>
                <Field label={t("reviewPrinted")} inputMode="numeric" maxLength={2} value={printed} onChange={(e) => setPrinted(e.target.value)} />
                <label className="flex min-h-11 items-center gap-3">
                  <input type="checkbox" className="size-5" checked={countsDriver} onChange={(e) => setCountsDriver(e.target.checked)} />
                  {t("reviewCountsDriver")}
                </label>
                <Field
                  label={t("reviewConfirmSeats")}
                  inputMode="numeric"
                  maxLength={2}
                  value={confirmed}
                  onChange={(e) => setConfirmed(e.target.value)}
                  error={wrong && !seatsFine ? t("reviewErrorSeats") : undefined}
                />
              </>
            )}
          </DecisionPanel>
          <History entries={check.history} />
        </div>
      </div>
    </div>
  );
}

/** Where the seats are now, and the layouts before. Trips on sale keep the layout that they were sold with. */
function Layouts({ check }: { check: VehicleCheck }) {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const [shown, setShown] = useState(check.layouts[0]?.version);
  const layout = check.layouts.find((one) => one.version === shown) ?? check.layouts[0];
  if (!layout) return null;
  const closed = layout.seats.filter((seat) => seat.kind === "CLOSED").length;
  const name = (one: typeof layout) => [dayTime(one.at), t(templateNames[one.template][0]), one.by].filter(Boolean).join(", ");
  return (
    <Panel title={t("ownLayout")}>
      <p className="font-semibold">{t(templateNames[layout.template][0])}</p>
      <SeatPlan seats={vanPlan(layout.seats)} title={t(templateNames[layout.template][0])} />
      <p className="text-center text-muted">{t("layoutCounts", { open: layout.seats.length - closed, closed })}</p>
      {check.layouts.length > 1 && (
        <Field label={t("adminLayouts")}>
          {(props) => (
            <select {...props} value={layout.version} onChange={(event) => setShown(Number(event.target.value))}>
              {check.layouts.map((one) => (
                <option key={one.version} value={one.version}>
                  {`${t("adminLayoutVersion", { version: one.version })}: ${name(one)}`}
                </option>
              ))}
            </select>
          )}
        </Field>
      )}
    </Panel>
  );
}
