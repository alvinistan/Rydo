import { Panel } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { useState } from "react";
import { useTranslation } from "react-i18next";
import { FileButton, fileBody, PrivateFile, toJpeg } from "../files";
import { Failure } from "../private";
import { api } from "../session";
import { type PhotoView, useChange, type Vehicle } from "./api";

const errors = { VEHICLE_LOCKED: "errorLocked" } as const;

export const photoViews = {
  FRONT: "viewFront",
  BACK: "viewBack",
  LEFT: "viewLeft",
  RIGHT: "viewRight",
  INSIDE_FRONT: "viewInsideFront",
  INSIDE_SEATS: "viewInsideSeats",
} as const satisfies Record<PhotoView, MessageKey>;

export function VehiclePhotos({ vehicle, locked }: { vehicle: Vehicle; locked: boolean }) {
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
        {(Object.keys(photoViews) as PhotoView[]).map((view) => (
          <div key={view} className="flex min-w-0 flex-col gap-2">
            <span className="font-semibold">{t(photoViews[view])}</span>
            {vehicle.photos.includes(view) && (
              <PrivateFile
                id={`${vehicle.id}-${view}-${version}`}
                alt={t(photoViews[view])}
                className="h-40"
                load={() => api.GET("/api/v1/vehicles/{id}/images/{view}", { params: { path: { id: vehicle.id, view } }, parseAs: "blob" })}
              />
            )}
            {!locked && (
              <FileButton
                label={t(vehicle.photos.includes(view) ? "paperReplace" : "paperUpload")}
                name={t(photoViews[view])}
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
