import { useTranslation } from "react-i18next";
import { useConfig } from "./backend";

/** Days and times as people in Sri Lanka read them, wherever the computer is. */
export function useDates() {
  const { i18n } = useTranslation();
  const timeZone = useConfig().data?.timeZone ?? "Asia/Colombo";
  const moment = new Intl.DateTimeFormat(i18n.language, { dateStyle: "medium", timeZone });
  const plainDay = new Intl.DateTimeFormat(i18n.language, { dateStyle: "medium", timeZone: "UTC" });
  return {
    /** For a moment, such as 2026-12-30T10:00:00Z. */
    dayOf: (instant: string) => moment.format(new Date(instant)),
    /** For a day without a time, such as 2026-12-30. */
    day: (date: string) => plainDay.format(new Date(`${date}T00:00:00Z`)),
    /** Today there, as 2026-12-30. */
    today: new Intl.DateTimeFormat("en-CA", { timeZone }).format(new Date()),
  };
}
