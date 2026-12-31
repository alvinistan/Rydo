import { cn } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { useTranslation } from "react-i18next";
import type { Seat } from "./api";

function look(seat: Seat, mine: boolean): { text: MessageKey; style: string } {
  if (mine) return { text: "seatYours", style: "border-blue bg-blue text-white" };
  if (seat.state === "BOOKED") return { text: "seatBooked", style: "border-line bg-line text-muted" };
  if (seat.state === "HELD") return { text: "seatHeld", style: "border-orange bg-orange/10 text-orange-text" };
  if (seat.state === "BLOCKED") return { text: "seatNotSold", style: "border-line bg-line text-muted" };
  return seat.ladies ? { text: "seatWomen", style: "border-green-text bg-surface" } : { text: "seatFree", style: "border-muted bg-surface" };
}

/** The seats from above, with the front at the top. The driver sits on the right. */
export function SeatMap({ seats, chosen, onPick }: { seats: Seat[]; chosen: number[]; onPick: (seat: number) => void }) {
  const { t } = useTranslation();
  const rows = Array.from({ length: Math.max(1, ...seats.map((seat) => seat.row)) }, (_, i) => i + 1);
  const columns = Array.from({ length: Math.max(4, ...seats.map((seat) => seat.column)) }, (_, i) => i + 1);
  return (
    <div className="flex flex-col items-center gap-2 self-center rounded-t-[2.5rem] rounded-b-2xl border border-line bg-surface px-3 py-5 sm:px-5">
      <span className="text-sm text-muted">{t("seatFront")}</span>
      {rows.map((row) => (
        <div key={row} className="flex gap-2">
          {columns.map((column) => {
            const seat = seats.find((one) => one.row === row && one.column === column);
            if (!seat) {
              return (
                <span key={column} className="flex h-14 w-16 items-center justify-center text-sm text-muted">
                  {row === 1 && column === columns.length ? t("appDriver") : ""}
                </span>
              );
            }
            const mine = chosen.includes(seat.seatNo);
            const { text, style } = look(seat, mine);
            return (
              <button
                key={column}
                type="button"
                aria-pressed={mine}
                aria-label={`${t("seatOne", { label: seat.label })}, ${t(text)}`}
                disabled={!mine && seat.state !== "AVAILABLE"}
                onClick={() => onPick(seat.seatNo)}
                className={cn("flex h-14 w-16 cursor-pointer flex-col items-center justify-center overflow-hidden rounded-lg border-2 disabled:cursor-default", style)}
              >
                <span className="leading-tight font-bold">{seat.label}</span>{" "}
                <span className="max-w-full truncate px-0.5 text-xs leading-tight">{t(text)}</span>
              </button>
            );
          })}
        </div>
      ))}
    </div>
  );
}
