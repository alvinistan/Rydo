import type { components } from "@marketplace/api-client";
import { Facts } from "@marketplace/design-system";
import { useTranslation } from "react-i18next";
import { useDates } from "./dates";

/** How many women and men travel. Names appear only after the admin or the clock has released them. */
export function PassengerNumbers({ numbers }: { numbers: components["schemas"]["PassengerSummary"] }) {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const waits = numbers.status === "NOT_RELEASED" || numbers.status === "SCHEDULED";
  return (
    <>
      <Facts
        rows={[
          [t("goPassengers"), String(numbers.passengers)],
          [t("privWomen"), String(numbers.women)],
          [t("privMen"), String(numbers.men)],
          [t("privNotStated"), numbers.notStated > 0 ? String(numbers.notStated) : undefined],
          [t("privSeats"), String(numbers.seats)],
          [t("privBookings"), String(numbers.bookings)],
        ]}
      />
      {waits && <p className="text-muted">{numbers.releasesAt ? t("privFrom", { time: dayTime(numbers.releasesAt) }) : t("privWaits")}</p>}
    </>
  );
}
