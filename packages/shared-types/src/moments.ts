const DAY = 24 * 60 * 60_000;

/** The moment when clocks in this time zone show this day (2026-12-30) and time (14:00). */
export function momentAt(day: string, time: string, timeZone: string): Date {
  const asUtc = Date.parse(`${day}T${time}:00Z`);
  const offset = (at: number) => {
    const shown = new Intl.DateTimeFormat("sv-SE", { timeZone, dateStyle: "short", timeStyle: "medium" }).format(at);
    return Date.parse(`${shown.replace(" ", "T")}Z`) - at;
  };
  // The second step matters only on days when clocks change.
  const first = asUtc - offset(asUtc);
  return new Date(asUtc - offset(first));
}

/** The first moment with this time on the clock at or after another moment, so 02:00 after 23:00 is on the next day. */
export function nextTime(after: Date, time: string, timeZone: string): Date {
  const day = (at: number) => new Intl.DateTimeFormat("en-CA", { timeZone }).format(at);
  const sameDay = momentAt(day(after.getTime()), time, timeZone);
  return sameDay >= after ? sameDay : momentAt(day(after.getTime() + DAY), time, timeZone);
}

/** The time on the clock, as 14:00, for a time input. */
export function clockTime(at: Date, timeZone: string): string {
  return new Intl.DateTimeFormat("en-GB", { timeZone, hour: "2-digit", minute: "2-digit" }).format(at);
}
