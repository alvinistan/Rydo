import { useTranslation } from "react-i18next";
import { useConfig } from "./backend";

/** Days and times as people in Sri Lanka read them, wherever the computer is. */
export function useDates() {
  const { i18n } = useTranslation();
  const timeZone = useConfig().data?.timeZone ?? "Asia/Colombo";
  const moment = new Intl.DateTimeFormat(i18n.language, { dateStyle: "medium", timeZone });
  const dayTime = new Intl.DateTimeFormat(i18n.language, { weekday: "short", day: "numeric", month: "short", hour: "numeric", minute: "2-digit", timeZone });
  const time = new Intl.DateTimeFormat(i18n.language, { hour: "numeric", minute: "2-digit", timeZone });
  const shortDay = new Intl.DateTimeFormat(i18n.language, { weekday: "short", day: "numeric", timeZone: "UTC" });
  const weekday = new Intl.DateTimeFormat(i18n.language, { weekday: "short", timeZone: "UTC" });
  const dayOfWeek = new Intl.DateTimeFormat(i18n.language, { weekday: "short", day: "numeric", month: "short", timeZone: "UTC" });
  const calendar = new Intl.DateTimeFormat("en-CA", { timeZone });
  const plainDay = new Intl.DateTimeFormat(i18n.language, { dateStyle: "medium", timeZone: "UTC" });
  return {
    timeZone,
    /** Weekday, day and time of a moment. */
    dayTime: (instant: string | Date) => dayTime.format(new Date(instant)),
    /** Only the time of a moment. */
    time: (instant: string | Date) => time.format(new Date(instant)),
    /** Weekday and day of a day without a time. */
    shortDay: (date: string) => shortDay.format(new Date(`${date}T00:00:00Z`)),
    /** Weekday, day and month of a day without a time. */
    dayOfWeek: (date: string) => dayOfWeek.format(new Date(`${date}T00:00:00Z`)),
    /** The name of a weekday, 1 for Monday. The 1st of January 2024 was one. */
    weekday: (number: number) => weekday.format(Date.UTC(2024, 0, number)),
    /** The day of a moment there, as 2026-12-30. */
    calendarDay: (instant: string | Date) => calendar.format(new Date(instant)),
    /** For a moment, such as 2026-12-30T10:00:00Z. */
    dayOf: (instant: string) => moment.format(new Date(instant)),
    /** For a day without a time, such as 2026-12-30. */
    day: (date: string) => plainDay.format(new Date(`${date}T00:00:00Z`)),
    /** Today there, as 2026-12-30. */
    today: calendar.format(new Date()),
  };
}

/** Amounts as "LKR 4,500", with cents only where there are any. */
export function useMoney() {
  const { i18n } = useTranslation();
  const currency = useConfig().data?.currency ?? "LKR";
  return (amount: number) => {
    const number = new Intl.NumberFormat(i18n.language, { minimumFractionDigits: Number.isInteger(amount) ? 0 : 2, maximumFractionDigits: 2 });
    return `${currency} ${number.format(amount)}`;
  };
}
