import { cn } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { useTranslation } from "react-i18next";
import type { SeatTemplate } from "./company/api";

export interface PlanSeat {
  label: string;
  row: number;
  column: number;
  ladies: boolean;
  state: "AVAILABLE" | "HELD" | "BOOKED" | "BLOCKED";
}

export const templateNames = {
  STANDARD: ["layoutStandard", "layoutStandardHelp"],
  BUS: ["layoutBus", "layoutBusHelp"],
  NO_SEATS: ["layoutNone", "layoutNoneHelp"],
  CUSTOM: ["layoutCustom", "layoutCustomHelp"],
} as const satisfies Record<SeatTemplate, readonly [MessageKey, MessageKey]>;

/** The usual layout of a van, before anybody has booked. */
export const vanPlan = (seats: { label: string; row: number; column: number; kind: string }[]): PlanSeat[] =>
  seats.map(({ label, row, column, kind }) => ({ label, row, column, ladies: kind === "LADIES", state: kind === "CLOSED" ? "BLOCKED" : "AVAILABLE" }));

interface Props<Seat extends PlanSeat> {
  seats: Seat[];
  /** What the picture shows, for people who cannot see it. Only without onPick, because then the seats are not buttons. */
  title?: string;
  isChosen?: (seat: Seat) => boolean;
  canPick?: (seat: Seat) => boolean;
  onPick?: (seat: Seat) => void;
}

/** Grey with a red cross: this seat is not for sale. */
export function Cross() {
  return (
    <svg aria-hidden="true" viewBox="0 0 24 24" className="size-5 shrink-0 stroke-danger" strokeWidth="4" strokeLinecap="round">
      <path d="M5 5 19 19M19 5 5 19" />
    </svg>
  );
}

function look(seat: PlanSeat, mine: boolean): { text: MessageKey; style: string } {
  if (mine) return { text: "seatYours", style: "border-blue bg-blue text-white" };
  if (seat.state === "BOOKED") return { text: "seatBooked", style: "border-muted bg-muted text-white" };
  if (seat.state === "HELD") return { text: "seatHeld", style: "border-orange bg-orange/10 text-orange-text" };
  if (seat.state === "BLOCKED") return { text: "seatNotSold", style: "border-line bg-line text-muted" };
  return seat.ladies ? { text: "seatWomen", style: "border-green-text bg-surface" } : { text: "seatFree", style: "border-muted bg-surface" };
}

/** The seats of a van from above, with the front at the top. The driver sits on the right. */
export function SeatPlan<Seat extends PlanSeat>({ seats, title, isChosen = () => false, canPick = () => true, onPick }: Props<Seat>) {
  const { t } = useTranslation();
  const rows = Array.from({ length: Math.max(1, ...seats.map((seat) => seat.row)) }, (_, i) => i + 1);
  const columns = Array.from({ length: Math.max(4, ...seats.map((seat) => seat.column)) }, (_, i) => i + 1);
  const said = (seat: Seat) => `${t("seatOne", { label: seat.label })}, ${t(look(seat, isChosen(seat)).text)}`;
  const named = onPick ? {} : { role: "img", "aria-label": [title, ...seats.map(said)].filter(Boolean).join(". ") };
  return (
    <div {...named} className="flex max-w-full flex-col items-center gap-2 self-center rounded-t-[2.5rem] rounded-b-2xl border border-line bg-surface px-3 py-5 sm:px-5">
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
            const { text, style } = look(seat, isChosen(seat));
            const box = cn("flex h-14 w-16 flex-col items-center justify-center overflow-hidden rounded-lg border-2", style);
            const inside = (
              <>
                <span className="leading-tight font-bold">{seat.label}</span>{" "}
                {seat.state === "BLOCKED" ? <Cross /> : <span className="max-w-full truncate px-0.5 text-xs leading-tight">{t(text)}</span>}
              </>
            );
            return onPick ? (
              <button
                key={column}
                type="button"
                aria-pressed={isChosen(seat)}
                aria-label={said(seat)}
                disabled={!canPick(seat)}
                onClick={() => onPick(seat)}
                className={cn(box, "cursor-pointer disabled:cursor-default")}
              >
                {inside}
              </button>
            ) : (
              <span key={column} className={box}>
                {inside}
              </span>
            );
          })}
        </div>
      ))}
    </div>
  );
}
