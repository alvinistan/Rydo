import { api, photoViews, Picture, useSessionStatus } from "@marketplace/web-core";
import { useState } from "react";
import { useTranslation } from "react-i18next";
import { initials } from "./rides";

/** The front and the back show the number plate, so only somebody who has paid sees them. */
type View = Exclude<keyof typeof photoViews, "FRONT" | "BACK">;

const views: View[] = ["LEFT", "RIGHT", "INSIDE_FRONT", "INSIDE_SEATS"];

/** One photo at a time, because many people pay for each megabyte. */
export function CarPhotos({ trip, car }: { trip: string; car: string }) {
  const { t } = useTranslation();
  const [view, setView] = useState<View>("LEFT");
  return (
    <div className="flex flex-col gap-3">
      <div className="flex h-60 items-center justify-center overflow-hidden rounded-2xl bg-navy text-white sm:h-80">
        <Picture
          key={view}
          id={`${trip}-${view}`}
          alt={`${car}: ${t(photoViews[view])}`}
          className="size-full object-contain"
          load={() => api.GET("/api/v1/car-sharing/trips/{id}/photos/{view}", { params: { path: { id: trip, view } }, parseAs: "blob" })}
        >
          <span className="p-4 text-center font-semibold">{t(photoViews[view])}</span>
        </Picture>
      </div>
      <div className="flex flex-wrap gap-2">
        {views.map((one) => (
          <button
            key={one}
            type="button"
            aria-pressed={one === view}
            onClick={() => setView(one)}
            className={`min-h-11 rounded-full border px-4 font-semibold ${one === view ? "border-navy bg-navy text-white" : "border-line bg-surface"}`}
          >
            {t(photoViews[one])}
          </button>
        ))}
      </div>
    </div>
  );
}

/** The face of the owner for people who are logged in, and the initials for everybody else. */
export function OwnerFace({ name, trip, booking }: { name: string; trip?: string; booking?: string }) {
  const { t } = useTranslation();
  const letters = (
    <span aria-hidden className="flex size-16 shrink-0 items-center justify-center rounded-full bg-blue/10 text-lg font-bold text-navy">
      {initials(name)}
    </span>
  );
  if (useSessionStatus() !== "in") return letters;
  return (
    <Picture
      id={trip ?? booking ?? ""}
      alt={t("rideOwnerPhoto", { name })}
      className="size-16 shrink-0 rounded-full object-cover"
      load={() =>
        booking
          ? api.GET("/api/v1/car-sharing/bookings/{id}/photos/{photo}", { params: { path: { id: booking, photo: "OWNER" } }, parseAs: "blob" })
          : api.GET("/api/v1/car-sharing/trips/{id}/owner-photo", { params: { path: { id: trip ?? "" } }, parseAs: "blob" })
      }
    >
      {letters}
    </Picture>
  );
}

/** With its number plate, to find the car in the street. */
export function BookedCarPhoto({ booking, car }: { booking: string; car: string }) {
  return (
    <Picture
      id={booking}
      alt={car}
      className="max-h-72 w-full rounded-xl bg-canvas object-contain"
      load={() => api.GET("/api/v1/car-sharing/bookings/{id}/photos/{photo}", { params: { path: { id: booking, photo: "CAR" } }, parseAs: "blob" })}
    />
  );
}
