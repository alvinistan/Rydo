import { Button, Facts, Panel } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { api, Failure, Field, FileButton, fileBody, PaperRow, PrivateFile, toJpeg, useDates, Waiting } from "@marketplace/web-core";
import { useState } from "react";
import { useTranslation } from "react-i18next";
import { Link, useNavigate, useParams } from "react-router";
import { type PhotoView, useChange, useDrivers, useVehicle, type Vehicle } from "./api";
import { Message } from "./parts";
import { SeatLayout } from "./seat-layout";
import { VehicleForm } from "./vehicle-form";
import { VehiclePill } from "./vehicles-page";

const errors = {
  DRIVER_HAS_VEHICLE: "errorDriverBusy",
  DRIVER_NOT_AVAILABLE: "errorDriverUnavailable",
  PHOTOS_MISSING: "errorPapersMissing",
  VEHICLE_LOCKED: "errorLocked",
} as const;
const papers = [
  ["REGISTRATION", false, false],
  ["INSURANCE", true, false],
  ["REVENUE_LICENCE", true, false],
  ["FITNESS", true, true],
  ["PASSENGER_PERMIT", true, true],
] as const;
export const views = {
  FRONT: "viewFront",
  BACK: "viewBack",
  LEFT: "viewLeft",
  RIGHT: "viewRight",
  INSIDE_FRONT: "viewInsideFront",
  INSIDE_SEATS: "viewInsideSeats",
} as const satisfies Record<PhotoView, MessageKey>;

export function VehiclePage() {
  const { id = "" } = useParams();
  const vehicle = useVehicle(id);
  if (!vehicle.data) return <Waiting error={vehicle.error} retry={vehicle.refetch} own={{ VEHICLE_NOT_FOUND: "notFoundTitle" }} />;
  return <Page vehicle={vehicle.data} />;
}

function Page({ vehicle }: { vehicle: Vehicle }) {
  const { t } = useTranslation();
  const [editing, setEditing] = useState(false);
  const path = { params: { path: { id: vehicle.id } } };
  const send = useChange(({ type, file, expiresOn }: { type: (typeof papers)[number][0]; file: File; expiresOn: string | undefined }) =>
    api.POST("/api/v1/vehicles/{id}/documents", { params: { ...path.params, query: { type, ...(expiresOn && { expiresOn }) } }, ...fileBody(file) }),
  );
  const submit = useChange(() => api.POST("/api/v1/vehicles/{id}/submit", path));
  const open = ["DRAFT", "MORE_INFO", "REJECTED"].includes(vehicle.verificationStatus);
  const pending = vehicle.verificationStatus === "PENDING";
  const suspended = vehicle.operatingStatus === "SUSPENDED";
  const photosMissing = Object.keys(views).length - vehicle.photos.length;
  return (
    <div className="flex flex-col gap-5">
      <Link to="/vehicles" className="inline-flex min-h-11 items-center self-start text-blue-dark underline">
        {t("ownVehicles")}
      </Link>
      <div className="flex flex-wrap items-center gap-3">
        <h1 className="text-2xl font-bold">
          {vehicle.title}, {vehicle.registrationNumber}
        </h1>
        <VehiclePill vehicle={vehicle} />
      </div>
      {vehicle.message && <Message text={vehicle.message} />}
      {pending && <p className="text-muted">{t("ownVehicleChecking")}</p>}
      {vehicle.renewal && <p className="text-muted">{t("ownRenewal")}</p>}
      <div className="grid items-start gap-5 xl:grid-cols-2">
        <div className="flex min-w-0 flex-col gap-5">
          <DriversPanel vehicle={vehicle} />
          <Panel title={t("ownVehiclePapers")}>
            {papers.map(([type, ends, optional]) => (
              <PaperRow
                key={type}
                type={type}
                papers={vehicle.documents}
                ends={ends}
                optional={optional}
                locked={pending || suspended}
                send={(file, expiresOn) => send.mutateAsync({ type, file, expiresOn })}
              />
            ))}
          </Panel>
          <Photos vehicle={vehicle} locked={!open || suspended} />
        </div>
        <div className="flex min-w-0 flex-col gap-5">
          <Panel title={t("ownPassengerSeats")}>
            <Facts
              rows={[
                [t("ownDeclared"), String(vehicle.declaredSeats)],
                [t("ownOnRegistration"), vehicle.documentSeats === undefined ? t("ownNotYet") : String(vehicle.documentSeats)],
                [t("ownConfirmed"), vehicle.verifiedSeats === undefined ? t("ownNotYet") : String(vehicle.verifiedSeats)],
              ]}
            />
            <p className="text-sm text-muted">{t("ownSeatLimit")}</p>
          </Panel>
          {/* The key starts it again when another layout arrives. */}
          <SeatLayout key={JSON.stringify(vehicle.seats)} vehicle={vehicle} />
          <Panel
            title={t("ownVehicleDetails")}
            action={
              !editing &&
              !pending &&
              !suspended && (
                <Button variant="outline" onClick={() => setEditing(true)}>
                  {t("ownEdit")}
                </Button>
              )
            }
          >
            {editing ? (
              <VehicleForm vehicle={vehicle} onDone={() => setEditing(false)} onCancel={() => setEditing(false)} />
            ) : (
              <Facts
                rows={[
                  [t("ownVariant"), [vehicle.modelCode, vehicle.variant].filter(Boolean).join(", ")],
                  [t("ownYear"), String(vehicle.manufactureYear)],
                  [t("ownAc"), t(vehicle.airConditioned ? "yes" : "no")],
                  [t("ownColour"), vehicle.colour],
                  [t("ownLuggage"), vehicle.luggagePieces === undefined ? undefined : String(vehicle.luggagePieces)],
                ]}
              />
            )}
          </Panel>
        </div>
      </div>
      {open && !suspended && (
        <div className="flex flex-col items-start gap-3">
          <Failure error={submit.error} own={errors} />
          {vehicle.missingDocuments.length > 0 && <p className="text-muted">{t("errorPapersMissing")}</p>}
          {photosMissing > 0 && <p className="text-muted">{t("ownPhotosMissing", { count: photosMissing })}</p>}
          <Button disabled={vehicle.missingDocuments.length > 0 || photosMissing > 0 || editing || submit.isPending} onClick={() => submit.mutate()}>
            {t("sendForCheck")}
          </Button>
        </div>
      )}
      {!suspended && <Use vehicle={vehicle} />}
    </div>
  );
}

function DriversPanel({ vehicle }: { vehicle: Vehicle }) {
  const { t } = useTranslation();
  const { dayOf, today } = useDates();
  const drivers = useDrivers();
  const [driverId, setDriverId] = useState("");
  const [from, setFrom] = useState("");
  const path = { params: { path: { id: vehicle.id } } };
  const assign = useChange((role: "primary" | "backup") => {
    const body = { driverId, ...(from && { from }) };
    return role === "primary"
      ? api.POST("/api/v1/vehicles/{id}/driver-assignments/primary", { ...path, body })
      : api.POST("/api/v1/vehicles/{id}/driver-assignments/backup", { ...path, body });
  });
  const end = useChange((assignmentId: string) =>
    api.DELETE("/api/v1/vehicles/{id}/driver-assignments/{assignmentId}", { params: { path: { id: vehicle.id, assignmentId } } }),
  );
  const now = Date.now();
  const over = (d: Vehicle["drivers"][number]) => d.until !== undefined && Date.parse(d.until) <= now;
  const active = vehicle.drivers.filter((d) => !over(d));
  const earlier = vehicle.drivers.filter(over);
  const choices = drivers.data?.filter((d) => d.state !== "INACTIVE" && d.state !== "SUSPENDED") ?? [];
  return (
    <>
      <Panel title={t("ownWhoDrives")}>
        {active.length === 0 && <p className="text-muted">{t("ownNoDriver")}</p>}
        {active.map((d) => (
          <div key={d.id} className="flex flex-wrap items-center justify-between gap-3">
            <div className="flex flex-col">
              <span className="font-semibold">{d.name}</span>
              <span className="text-sm text-muted">
                {t(!d.current ? "ownFromDate" : d.role === "PRIMARY" ? "ownMainDriver" : "ownBackupDriver", { date: dayOf(d.from) })}
              </span>
            </div>
            <Button variant="outline" disabled={end.isPending} aria-label={`${t("ownEnd")}: ${d.name}`} onClick={() => end.mutate(d.id)}>
              {t("ownEnd")}
            </Button>
          </div>
        ))}
        {choices.length === 0 ? (
          <Link to="/drivers" className="inline-flex min-h-11 items-center self-start text-blue-dark underline">
            {t("ownAddDriverFirst")}
          </Link>
        ) : (
          <>
            <div className="grid gap-4 sm:grid-cols-2">
              <Field label={t("ownDriver")}>
                {(props) => (
                  <select {...props} value={driverId} onChange={(e) => setDriverId(e.target.value)}>
                    <option value="">{t("ownChoose")}</option>
                    {choices.map((d) => (
                      <option key={d.id} value={d.id}>
                        {d.fullName}
                      </option>
                    ))}
                  </select>
                )}
              </Field>
              <Field label={t("ownFirstDay")} type="date" min={today} value={from} onChange={(e) => setFrom(e.target.value)} />
            </div>
            <div className="flex flex-wrap gap-3">
              <Button disabled={!driverId || assign.isPending} onClick={() => assign.mutate("primary")}>
                {t("ownSetMain")}
              </Button>
              <Button variant="outline" disabled={!driverId || assign.isPending} onClick={() => assign.mutate("backup")}>
                {t("ownSetBackup")}
              </Button>
            </div>
          </>
        )}
        <Failure error={assign.error ?? end.error ?? drivers.error} own={errors} />
      </Panel>
      {earlier.length > 0 && (
        <Panel title={t("ownEarlierDrivers")}>
          <Facts rows={earlier.map((d) => [d.name, t("ownDates", { from: dayOf(d.from), until: dayOf(d.until ?? d.from) })])} />
        </Panel>
      )}
    </>
  );
}

function Photos({ vehicle, locked }: { vehicle: Vehicle; locked: boolean }) {
  const { t } = useTranslation();
  const [version, setVersion] = useState(0);
  const send = useChange(async ({ view, file }: { view: PhotoView; file: File }) => {
    const photo = await toJpeg(file).catch(() => {
      throw new PictureError();
    });
    await api.PUT("/api/v1/vehicles/{id}/images/{view}", { params: { path: { id: vehicle.id, view } }, ...fileBody(photo) });
    setVersion((n) => n + 1);
  });
  return (
    <Panel title={t("ownPhotos")}>
      <div className="grid gap-4 sm:grid-cols-2">
        {(Object.keys(views) as PhotoView[]).map((view) => (
          <div key={view} className="flex min-w-0 flex-col gap-2">
            <span className="font-semibold">{t(views[view])}</span>
            {vehicle.photos.includes(view) && (
              <PrivateFile
                id={`${vehicle.id}-${view}-${version}`}
                alt={t(views[view])}
                className="h-40"
                load={() => api.GET("/api/v1/vehicles/{id}/images/{view}", { params: { path: { id: vehicle.id, view } }, parseAs: "blob" })}
              />
            )}
            {!locked && (
              <FileButton
                label={t(vehicle.photos.includes(view) ? "paperReplace" : "paperUpload")}
                name={t(views[view])}
                accept="image/*"
                disabled={send.isPending}
                onFile={(file) => send.mutate({ view, file })}
              />
            )}
          </div>
        ))}
      </div>
      {send.error instanceof PictureError ? (
        <p role="alert" className="font-medium text-danger">
          {t("errorPicture")}
        </p>
      ) : (
        <Failure error={send.error} own={errors} />
      )}
    </Panel>
  );
}

class PictureError extends Error {}

function Use({ vehicle }: { vehicle: Vehicle }) {
  const { t } = useTranslation();
  const navigate = useNavigate();
  const [sure, setSure] = useState(false);
  const path = { params: { path: { id: vehicle.id } } };
  const used = vehicle.operatingStatus === "ACTIVE";
  const change = useChange(() => api.PUT("/api/v1/vehicles/{id}/status", { ...path, body: { status: used ? "UNAVAILABLE" : "ACTIVE" } }));
  const retire = useChange(async () => {
    await api.DELETE("/api/v1/vehicles/{id}", path);
    await navigate("/vehicles");
  });
  return (
    <div className="flex flex-col gap-3 border-t border-line pt-5">
      <Failure error={change.error ?? retire.error} />
      {sure ? (
        <div role="alertdialog" aria-label={t("ownRetire")} className="flex flex-wrap items-center gap-3">
          <span className="font-semibold">{t("ownRetireSure", { vehicle: vehicle.registrationNumber })}</span>
          <Button disabled={retire.isPending} onClick={() => retire.mutate()}>
            {t("ownRemove")}
          </Button>
          <Button variant="outline" onClick={() => setSure(false)}>
            {t("ownCancel")}
          </Button>
        </div>
      ) : (
        <div className="flex flex-wrap gap-3">
          <Button variant="outline" disabled={change.isPending} onClick={() => change.mutate()}>
            {t(used ? "ownPause" : "ownUseAgain")}
          </Button>
          <Button variant="outline" onClick={() => setSure(true)}>
            {t("ownRetire")}
          </Button>
        </div>
      )}
    </div>
  );
}
