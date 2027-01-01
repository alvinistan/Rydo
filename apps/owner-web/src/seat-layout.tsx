import { Button, cn, Panel, Status } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { api, Cross, Failure, type SeatPlace, templateNames, useChange, useSeatTemplates, type Vehicle } from "@marketplace/web-core";
import { useState } from "react";
import { useTranslation } from "react-i18next";

type Kind = SeatPlace["kind"];
const COLUMNS = [1, 2, 3, 4];
const next = { NORMAL: "LADIES", LADIES: "CLOSED", CLOSED: "NORMAL" } as const satisfies Record<Kind, Kind>;
const names = { NORMAL: "seatNormal", LADIES: "seatLadies", CLOSED: "seatNotSold" } as const satisfies Record<Kind, MessageKey>;
const looks = {
  NORMAL: "border-muted bg-surface",
  LADIES: "border-green-text bg-green/10",
  CLOSED: "border-line bg-line text-muted",
} satisfies Record<Kind, string>;
const errors = { TOO_MANY_SEATS: "errorManySeats", NO_SEATS_OPEN: "errorNoSeatsOpen" } as const;

const at = (seats: SeatPlace[], row: number, column: number) => seats.find((s) => s.row === row && s.column === column);

/** The seats from above, with the front at the top. The driver sits on the right. */
export function SeatLayout({ vehicle }: { vehicle: Vehicle }) {
  const { t } = useTranslation();
  const [seats, setSeats] = useState<SeatPlace[]>(() => vehicle.seats.map(({ row, column, kind }) => ({ row, column, kind: kind as Kind })));
  const [moving, setMoving] = useState(false);
  const save = useChange((body: SeatPlace[]) =>
    api.PUT("/api/v1/vehicles/{id}/seat-layout", { params: { path: { id: vehicle.id } }, body: { seats: body } }),
  );
  const change = (list: SeatPlace[]) => {
    save.reset();
    setSeats(list);
  };
  const limit = vehicle.verifiedSeats ?? vehicle.declaredSeats;
  const templates = useSeatTemplates(limit).data ?? [];
  const lastRow = Math.max(1, ...seats.map((s) => s.row));
  const rows = Array.from({ length: Math.min(20, lastRow + (moving ? 1 : 0)) }, (_, i) => i + 1);
  // Numbered like the server does it: row by row, from the left.
  const order = seats.toSorted((a, b) => a.row - b.row || a.column - b.column);
  const open = seats.filter((s) => s.kind !== "CLOSED");

  const place = (row: number, column: number) => {
    if (row === 1 && column === 4) {
      return (
        <span key={column} className="flex h-14 w-16 items-center justify-center text-sm text-muted">
          {t("seatDriver")}
        </span>
      );
    }
    const seat = at(seats, row, column);
    if (!seat) {
      return moving ? (
        <button
          key={column}
          type="button"
          disabled={seats.length >= limit}
          aria-label={t("seatEmpty", { row, column })}
          onClick={() => change([...seats, { row, column, kind: "NORMAL" }])}
          className="h-14 w-16 cursor-pointer rounded-lg border-2 border-dashed border-line text-xl text-muted disabled:cursor-default disabled:opacity-40"
        >
          +
        </button>
      ) : (
        <span key={column} className="h-14 w-16" />
      );
    }
    const label = order.indexOf(seat) + 1;
    return (
      <button
        key={column}
        type="button"
        aria-label={t("seatName", { label, kind: t(names[seat.kind]) })}
        onClick={() => change(moving ? seats.filter((s) => s !== seat) : seats.map((s) => (s === seat ? { ...s, kind: next[s.kind] } : s)))}
        className={cn("flex h-14 w-16 cursor-pointer flex-col items-center justify-center overflow-hidden rounded-lg border-2", looks[seat.kind])}
      >
        <span className="leading-tight font-bold">{label}</span>{" "}
        {seat.kind === "CLOSED" ? <Cross /> : <span className="max-w-full truncate px-0.5 text-xs leading-tight">{t(names[seat.kind])}</span>}
      </button>
    );
  };

  return (
    <Panel title={t("ownLayout")}>
      <p className="text-sm text-muted">{t(moving ? "ownLayoutMoveHelp" : "ownLayoutHelp")}</p>
      {templates.length > 1 && (
        <div role="group" aria-label={t("layoutStartFrom")} className="flex flex-wrap items-center gap-2">
          <span className="text-sm text-muted">{t("layoutStartFrom")}</span>
          {templates.map(({ template, seats: places }) => (
            <Button key={template} variant="outline" onClick={() => change(places.map(({ row, column, kind }) => ({ row, column, kind: kind as Kind })))}>
              {t(templateNames[template][0])}
            </Button>
          ))}
        </div>
      )}
      <div className="flex flex-col gap-2 self-center">
        {rows.map((row) => (
          <div key={row} className="flex gap-2">
            {COLUMNS.map((column) => place(row, column))}
          </div>
        ))}
      </div>
      <p className="text-center text-muted">{t("layoutCounts", { open: open.length, closed: seats.length - open.length })}</p>
      <p className="text-center font-semibold">{t("ownLayoutSum", { count: open.length, ladies: open.filter((s) => s.kind === "LADIES").length })}</p>
      <Failure error={save.error} own={errors} />
      <div aria-live="polite">{save.isSuccess && <Status tone="success">{t("saved")}</Status>}</div>
      <div className="flex flex-wrap gap-3">
        <Button disabled={open.length === 0 || moving || save.isPending} onClick={() => save.mutate(order)}>
          {t("ownLayoutSave")}
        </Button>
        <Button variant="outline" onClick={() => setMoving(!moving)}>
          {t(moving ? "ownLayoutDone" : "ownLayoutMove")}
        </Button>
      </div>
    </Panel>
  );
}
