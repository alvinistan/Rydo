import { cn } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { useTranslation } from "react-i18next";
import type { OfferDetail } from "./rides";

export type Seat = OfferDetail["seats"][number];
type Look = Seat["state"] | "LADIES";

const looks = {
  AVAILABLE: ["rideSeatFree", "border-seat-free bg-seat-free"],
  BOOKED: ["seatBooked", "border-seat-booked bg-seat-booked"],
  PENDING: ["rideSeatPending", "border-seat-pending bg-seat-pending"],
  LADIES: ["seatWomen", "border-orange bg-orange"],
  NOT_AVAILABLE: ["rideKept", "border-danger bg-danger text-white"],
} as const satisfies Record<Look, readonly [MessageKey, string]>;

/** The seats of a private car. There are only a few, so they stand in a row and not on a plan. */
export function SeatButtons({ seats, chosen = [], busy, onPick }: { seats: Seat[]; chosen?: Seat[]; busy?: boolean; onPick: (seat: Seat) => void }) {
  const { t } = useTranslation();
  return (
    <>
      <div className="flex flex-wrap gap-2">
        {seats.map((seat) => {
          const mine = chosen.includes(seat);
          const [name, colours] = looks[seat.state === "AVAILABLE" && seat.ladies ? "LADIES" : seat.state];
          const state = t(mine ? "seatYours" : name);
          return (
            <button
              key={seat.seatNo}
              type="button"
              aria-pressed={mine}
              aria-label={`${t("seatOne", { label: seat.label })}, ${state}`}
              disabled={busy || seat.state !== "AVAILABLE"}
              onClick={() => onPick(seat)}
              className={cn(
                "flex min-h-16 min-w-min flex-[1_0_5rem] cursor-pointer flex-col items-center justify-center rounded-xl border-2 px-2 disabled:cursor-default",
                mine ? "border-blue bg-blue text-white" : colours,
              )}
            >
              <span className="text-lg font-bold">{seat.label}</span>{" "}
              <span className="text-sm">{state}</span>
            </button>
          );
        })}
      </div>
      <ul aria-label={t("rideSeatColours")} className="flex flex-wrap gap-x-4 gap-y-1 text-sm">
        {Object.values(looks).map(([name, colours]) => (
          <li key={name} className="flex items-center gap-1.5">
            <span aria-hidden className={cn("size-4 rounded border", colours)} />
            {t(name)}
          </li>
        ))}
      </ul>
    </>
  );
}
