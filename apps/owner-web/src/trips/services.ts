import type { MessageKey } from "@marketplace/localization";
import { clockTime, momentAt, nextTime } from "@marketplace/shared-types";
import type { Place } from "@marketplace/web-core";
import type { Service, ServicePlan } from "../api";
import { amount, type StopRow, tripErrors } from "./trips";

export const weekdayNumbers = [1, 2, 3, 4, 5, 6, 7] as const;

export const dayProblems = {
  VAN_NOT_APPROVED: "tripVanNotApproved",
  VAN_PAPERS_END: "tripVanPapers",
  VAN_BUSY: "serviceVanBusy",
  NO_DRIVER: "serviceNoDriver",
} as const satisfies Record<NonNullable<Service["days"][number]["problem"]>, MessageKey>;

export const serviceErrors = {
  ...tripErrors,
  SERVICE_DATES_WRONG: "errorServiceDates",
  SERVICE_NOT_FOUND: "notFoundTitle",
  VEHICLE_NOT_FOUND: "errorTripChooseVan",
} as const satisfies Record<string, MessageKey>;

export interface ServiceForm {
  from: Place | undefined;
  to: Place | undefined;
  weekdays: number[];
  startsOn: string;
  /** Empty: no last day. */
  endsOn: string;
  leaves: string;
  /** Empty while the estimate of the road is used. */
  arrives: string;
  stops: StopRow[];
  seatPrice: string;
  transfers: boolean;
  vehicleId: string;
}

export const newService = (today: string): ServiceForm => ({
  from: undefined,
  to: undefined,
  weekdays: [...weekdayNumbers],
  startsOn: today,
  endsOn: "",
  leaves: "",
  arrives: "",
  stops: [],
  seatPrice: "",
  transfers: true,
  vehicleId: "",
});

export function formOfService(service: Service, timeZone: string): ServiceForm {
  const departs = momentAt(service.startsOn, service.leaves, timeZone);
  const clock = (minutes: number) => clockTime(new Date(departs.getTime() + minutes * 60_000), timeZone);
  return {
    from: service.from,
    to: service.to,
    weekdays: service.weekdays,
    startsOn: service.startsOn,
    endsOn: service.endsOn ?? "",
    leaves: service.leaves,
    arrives: clock(service.minutes),
    stops: service.stops.map((stop, key) => ({ key, kind: stop.pickup ? "PICKUP" : "DROPOFF", place: stop.place, time: clock(stop.minutes) })),
    seatPrice: service.seatPrice.toString(),
    transfers: service.acceptsTransfers,
    vehicleId: service.vehicleId,
  };
}

/** The first departure and its arrival, which every other day repeats. */
export function firstTrip(form: ServiceForm, roadMinutes: number | undefined, timeZone: string): { departs: Date; arrives: Date } | undefined {
  if (!form.startsOn || !form.leaves) return undefined;
  const departs = momentAt(form.startsOn, form.leaves, timeZone);
  if (form.arrives) return { departs, arrives: nextTime(new Date(departs.getTime() + 60_000), form.arrives, timeZone) };
  return roadMinutes === undefined ? undefined : { departs, arrives: new Date(departs.getTime() + roadMinutes * 60_000) };
}

/** What the server needs, or undefined while something is missing. */
export function planOf(form: ServiceForm, times: { departs: Date; arrives: Date } | undefined, timeZone: string): ServicePlan | undefined {
  const seatPrice = amount(form.seatPrice);
  if (!times || !seatPrice || !form.vehicleId || form.weekdays.length === 0) return undefined;
  const after = (at: Date) => Math.round((at.getTime() - times.departs.getTime()) / 60_000);
  const stops: ServicePlan["stops"] = [];
  for (const { place, time, kind } of form.stops) {
    if (!place || !time) return undefined;
    stops.push({ placeId: place.id, pickup: kind === "PICKUP", minutes: after(nextTime(times.departs, time, timeZone)) });
  }
  return {
    weekdays: [...form.weekdays].sort(),
    startsOn: form.startsOn,
    ...(form.endsOn && { endsOn: form.endsOn }),
    leaves: form.leaves,
    minutes: after(times.arrives),
    vehicleId: form.vehicleId,
    seatPrice,
    acceptsTransfers: form.transfers,
    stops: stops.sort((a, b) => a.minutes - b.minutes),
  };
}
