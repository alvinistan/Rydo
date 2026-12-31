import { Button, cn, Panel } from "@marketplace/design-system";
import { useMoney } from "@marketplace/web-core";
import { useState } from "react";
import { useTranslation } from "react-i18next";
import { Link, useSearchParams } from "react-router";
import type { PriceOffer } from "./offers";
import type { OfferDetail } from "./rides";
import { useSeatsText } from "./use-rides";

/**
 * The seats of a private car. There are only a few, so they stand in a row and not on a plan.
 * With an agreed price, exactly the seats that it was agreed for can be booked.
 */
export function SeatPicker({ detail, on, off, agreed }: { detail: OfferDetail; on: string; off: string; agreed?: PriceOffer | undefined }) {
  const { t } = useTranslation();
  const seatsText = useSeatsText();
  const money = useMoney();
  const [params] = useSearchParams();
  const [picked, setPicked] = useState<number[]>([]);
  // A seat that somebody else has taken in the meantime falls out of the choice.
  const chosen = detail.seats.filter((seat) => seat.free && picked.includes(seat.seatNo));
  const next = new URLSearchParams(params);
  next.set("on", on);
  next.set("off", off);
  next.set("seats", chosen.map((seat) => seat.seatNo).join(","));
  const ready = agreed ? chosen.length === agreed.seats : chosen.length > 0;
  return (
    <Panel title={t("seatChooseButton")}>
      {agreed && <p className="font-semibold">{t("offerExact", { count: agreed.seats })}</p>}
      <div className="flex flex-wrap gap-2">
        {detail.seats.map((seat) => {
          const mine = chosen.includes(seat);
          const state = t(mine ? "seatYours" : seat.free ? "seatFree" : seat.offered ? "seatBooked" : "rideKept");
          return (
            <button
              key={seat.seatNo}
              type="button"
              aria-pressed={mine}
              aria-label={`${t("seatOne", { label: seat.label })}, ${state}`}
              disabled={!seat.free}
              onClick={() => setPicked(mine ? picked.filter((no) => no !== seat.seatNo) : [...picked, seat.seatNo])}
              className={cn(
                "flex min-h-16 min-w-min flex-[1_0_5rem] cursor-pointer flex-col items-center justify-center rounded-xl border-2 px-2 disabled:cursor-default",
                mine ? "border-blue bg-blue text-white" : seat.free ? "border-muted bg-surface" : "border-line bg-line text-muted",
              )}
            >
              <span className="text-lg font-bold">{seat.label}</span>{" "}
              <span className="text-sm">{state}</span>
            </button>
          );
        })}
      </div>
      <p aria-live="polite" className="flex flex-wrap justify-between gap-3">
        <span>{chosen.length > 0 ? seatsText(chosen.map((seat) => seat.label)) : t("seatNoneChosen")}</span>
        <span className="font-bold">{money(chosen.length * (agreed ?? detail.offer).seatPrice)}</span>
      </p>
      {ready ? (
        <Button asChild>
          <Link to={`/cars/${detail.offer.id}/book?${next}`}>{t("rideBook")}</Link>
        </Button>
      ) : (
        <Button disabled>{t("rideBook")}</Button>
      )}
      {!agreed && detail.lowestOffer !== undefined && chosen.length > 0 && (
        <Button asChild variant="outline">
          <Link to={`/cars/${detail.offer.id}/offer?${next}`}>{t("offerMake")}</Link>
        </Button>
      )}
      <p className="text-sm text-muted">{t("rideHoldNote")}</p>
    </Panel>
  );
}
