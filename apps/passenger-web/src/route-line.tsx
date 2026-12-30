import { type Place, useDates, usePlaceName } from "@marketplace/web-core";

interface End {
  place: Place;
  at: string;
}

/** Where and when the passenger gets on and off. */
export function RouteLine({ on, off }: { on: End; off: End }) {
  const { dayTime, time, calendarDay } = useDates();
  const { name } = usePlaceName();
  const overnight = calendarDay(on.at) !== calendarDay(off.at);
  return (
    <ol className="flex flex-col gap-2">
      <li className="flex gap-3">
        <span aria-hidden className="mt-1.5 size-3 shrink-0 rounded-full border-2 border-blue" />
        <span className="flex flex-col">
          <span className="font-semibold">{name(on.place)}</span>
          <span className="text-sm text-muted">{dayTime(on.at)}</span>
        </span>
      </li>
      <li className="flex gap-3">
        <span aria-hidden className="mt-1.5 size-3 shrink-0 rounded-full bg-blue" />
        <span className="flex flex-col">
          <span className="font-semibold">{name(off.place)}</span>
          <span className="text-sm text-muted">{overnight ? dayTime(off.at) : time(off.at)}</span>
        </span>
      </li>
    </ol>
  );
}
