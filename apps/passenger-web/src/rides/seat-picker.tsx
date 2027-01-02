import { Button, Panel } from "@marketplace/design-system";
import { useMoney } from "@marketplace/web-core";
import { useState } from "react";
import { useTranslation } from "react-i18next";
import { Link, useSearchParams } from "react-router";
import type { OfferDetail } from "./rides";
import { SeatButtons } from "./seat-buttons";
import { useSeatsText } from "./use-rides";

/** Where a passenger chooses seats. */
export function SeatPicker({ detail, on, off }: { detail: OfferDetail; on: string; off: string }) {
  const { t } = useTranslation();
  const seatsText = useSeatsText();
  const money = useMoney();
  const [params] = useSearchParams();
  const [picked, setPicked] = useState<number[]>([]);
  // A seat that somebody else has taken in the meantime falls out of the choice.
  const chosen = detail.seats.filter((seat) => seat.state === "AVAILABLE" && picked.includes(seat.seatNo));
  const next = new URLSearchParams(params);
  next.set("on", on);
  next.set("off", off);
  next.set("seats", chosen.map((seat) => seat.seatNo).join(","));
  return (
    <Panel title={t("seatChooseButton")}>
      <SeatButtons
        seats={detail.seats}
        chosen={chosen}
        onPick={(seat) => setPicked(chosen.includes(seat) ? picked.filter((no) => no !== seat.seatNo) : [...picked, seat.seatNo])}
      />
      {detail.seats.some((seat) => seat.ladies) && <p className="text-sm text-muted">{t("seatWomenNote")}</p>}
      <p aria-live="polite" className="flex flex-wrap justify-between gap-3">
        <span>{chosen.length > 0 ? seatsText(chosen.map((seat) => seat.label)) : t("seatNoneChosen")}</span>
        <span className="font-bold">{money(chosen.length * detail.offer.seatPrice)}</span>
      </p>
      {chosen.length > 0 ? (
        <Button asChild>
          <Link to={`/cars/${detail.offer.id}/book?${next}`}>{t("rideBook")}</Link>
        </Button>
      ) : (
        <Button disabled>{t("rideBook")}</Button>
      )}
      <p className="text-sm text-muted">{t("rideHoldNote")}</p>
    </Panel>
  );
}
