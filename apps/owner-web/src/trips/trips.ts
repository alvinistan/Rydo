import type { PillTone } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { amount, clockTime, momentAt, nextTime } from "@marketplace/shared-types";
import type { DriverChoice, Place, PlanSeat, Trip, TripInput, VanChoice } from "@marketplace/web-core";

export const groups = ["coming", "road", "finished", "cancelled"] as const;
export type Group = (typeof groups)[number];

export const groupNames = { coming: "tripComing", road: "tripOnRoad", finished: "tripFinished", cancelled: "tripCancelled" } as const satisfies Record<Group, MessageKey>;

/** Drafts stay with the coming trips, also after their time, because somebody has to change or cancel them. */
export function groupOf(trip: Trip, now: Date): Group {
  if (trip.status === "CANCELLED" || trip.status === "WITHDRAWN") return "cancelled";
  if (trip.status === "IN_PROGRESS") return "road";
  if (trip.status === "COMPLETED") return "finished";
  // A trip with passengers is over only when somebody has finished it. Until then the company is not paid.
  if (trip.status !== "DRAFT" && new Date(trip.arrivesAt) < now) return trip.seatsBooked > 0 ? "road" : "finished";
  return "coming";
}

const FEW_HOURS = 48;

/** It leaves within two days and less than a third of its seats are sold. */
export const sellsFew = (trip: Trip, now: Date) =>
  trip.status === "PUBLISHED" && new Date(trip.departsAt).getTime() - now.getTime() < FEW_HOURS * 3_600_000 && trip.seatsBooked * 3 < trip.seats;

/** What the trip sells now, or why it does not sell. */
export function kindOf(trip: Trip): { text: MessageKey; tone: PillTone } {
  if (trip.status === "DRAFT") return { text: "tripDraft", tone: "wait" };
  if (trip.status === "CANCELLED") return { text: "tripCancelled", tone: "bad" };
  if (trip.status === "WITHDRAWN") return { text: "tripNotOnSale", tone: "plain" };
  if (trip.status === "PAUSED") return { text: "tripPaused", tone: "wait" };
  if (trip.status === "IN_PROGRESS") return { text: "tripOnRoad", tone: "good" };
  if (trip.status === "COMPLETED") return { text: "tripFinished", tone: "plain" };
  if (trip.seatsBooked > 0 && new Date(trip.arrivesAt) < new Date()) return { text: "tripNotFinished", tone: "wait" };
  const mode = trip.lockedMode ?? trip.mode;
  if (trip.seatsBooked === trip.seats) return { text: mode === "PRIVATE_ONLY" ? "tripFullVan" : "tripSoldOut", tone: "good" };
  return { text: mode === "SEAT_ONLY" ? "tripSeatsOnly" : mode === "PRIVATE_ONLY" ? "tripFullVan" : "tripBoth", tone: "plain" };
}

/** One group has booked the whole van. */
export const isHired = (trip: Trip) =>
  (trip.lockedMode ?? trip.mode) === "PRIVATE_ONLY" && trip.seatsBooked > 0 && (trip.status === "PUBLISHED" || trip.status === "IN_PROGRESS" || trip.status === "COMPLETED");

export const vanProblems = { NOT_APPROVED: "tripVanNotApproved", PAPERS_END: "tripVanPapers", BUSY: "tripBusy", NO_SEATS: "errorNoSeats" } as const satisfies Record<NonNullable<VanChoice["problem"]>, MessageKey>;
export const driverProblems = {
  NOT_APPROVED: "tripDriverNotApproved",
  LICENCE_ENDS: "tripDriverLicence",
  AWAY: "ownAway",
  BUSY: "tripBusy",
} as const satisfies Record<NonNullable<DriverChoice["problem"]>, MessageKey>;

export const tripErrors = {
  ALREADY_ON_BOARD: "errorOnBoard",
  CASH_WAS_TAKEN: "errorCashTaken",
  VEHICLE_BUSY: "errorTripVanBusy",
  DRIVER_BUSY: "errorTripDriverBusy",
  DRIVER_CANNOT_DRIVE: "errorTripDriver",
  VEHICLE_CANNOT_TRAVEL: "errorTripVan",
  CAR_SHARING_ONLY: "ownAddVans",
  COMPANY_NOT_VERIFIED: "errorTripCompany",
  TIMES_WRONG: "errorTripTimes",
  STOPS_WRONG: "errorTripStops",
  TRIP_STATUS_WRONG: "errorTripChanged",
  TOO_EARLY_TO_START: "errorGoEarly",
  TOO_EARLY_TO_FINISH: "errorGoFinishEarly",
  TRIP_HAS_NO_PASSENGERS: "errorGoNobody",
  TRIP_CANNOT_START: "errorGoBlocked",
  TRIP_HAS_PASSENGERS: "errorTripPassengers",
  SERVICE_DAY_FIXED: "errorServiceDayFixed",
  TRIP_NOT_FOUND: "notFoundTitle",
  SAME_PLACE: "errorTripSamePlace",
  PLACE_UNKNOWN: "errorTripPlace",
  PLACE_EXISTS: "errorTripStopExists",
  TOO_LATE_FOR_CHARGE: "errorExtraLate",
  TOO_MANY_CHARGES_OPEN: "errorExtraMany",
  EXTRA_CHARGES_OFF: "errorExtraOff",
  CHARGE_KIND_OFF: "errorExtraKind",
  CHARGE_TOO_HIGH: "errorExtraHigh",
  CHARGE_DECIDED: "extraGone",
  CASH_TOO_MUCH: "errorCashMuch",
  CASH_SETTLED: "errorCashSettled",
  TRIP_NOT_STARTED: "cashLater",
  SEAT_IN_USE: "errorSeatInUse",
  SEATS_CHANGED: "errorSeatsChanged",
  SEATS_WRONG: "errorSeatsChanged",
  SEATS_FIXED: "errorSeatsFixed",
  NO_SEATS_OPEN: "errorNoSeatsOpen",
  NO_SEATS: "errorNoSeats",
} as const satisfies Record<string, MessageKey>;

// ---- the form

export interface StopRow {
  key: number;
  kind: "PICKUP" | "DROPOFF";
  place: Place | undefined;
  time: string;
}

export interface TripForm {
  from: Place | undefined;
  to: Place | undefined;
  day: string;
  leaves: string;
  /** Empty while the estimate of the road is used. */
  arrives: string;
  /** Empty: on at the start, off at the end. */
  stops: StopRow[];
  mode: Trip["mode"];
  seatPrice: string;
  vanPrice: string;
  transfers: boolean;
  description: string;
  vehicleId: string;
  driverId: string;
  /** Numbers of the seats that are not for sale on this trip. Undefined: as in the van. */
  closed: string[] | undefined;
}

export const emptyForm: TripForm = {
  from: undefined,
  to: undefined,
  day: "",
  leaves: "",
  arrives: "",
  stops: [],
  mode: "FLEXIBLE",
  seatPrice: "",
  vanPrice: "",
  transfers: true,
  description: "",
  vehicleId: "",
  driverId: "",
  closed: undefined,
};

export function formOf(trip: Trip, day: string, timeZone: string): TripForm {
  const clock = (at: string) => clockTime(new Date(at), timeZone);
  const plain =
    trip.stops.length === 2 && trip.stops[0]?.place.id === trip.from.id && trip.stops[1]?.place.id === trip.to.id && trip.stops[0].at === trip.departsAt && trip.stops[1].at === trip.arrivesAt;
  return {
    from: trip.from,
    to: trip.to,
    day,
    leaves: clock(trip.departsAt),
    arrives: clock(trip.arrivesAt),
    stops: plain ? [] : trip.stops.map((stop, key) => ({ key, kind: stop.kind, place: stop.place, time: clock(stop.at) })),
    mode: trip.mode,
    seatPrice: trip.seatPrice?.toString() ?? "",
    vanPrice: trip.wholeVehiclePrice?.toString() ?? "",
    transfers: trip.acceptsTransfers,
    description: trip.description ?? "",
    vehicleId: trip.vehicle.id,
    driverId: "",
    closed: trip.ownSeats ? trip.closedSeats : undefined,
  };
}

/** The van as this trip sells it. Seats that the van does not have any more are left out. */
export function planOf(form: TripForm, van: VanChoice): PlanSeat[] {
  return van.layout.map(({ label, row, column, ladies, closed }) => ({
    label,
    row,
    column,
    ladies,
    state: (form.closed?.includes(label) ?? closed) ? "BLOCKED" : "AVAILABLE",
  }));
}

export const closedIn = (plan: PlanSeat[]) => plan.filter((seat) => seat.state === "BLOCKED").map((seat) => seat.label);

/** Departure and arrival. An arrival before the departure on the clock is on the next day. */
export function timesOf(form: TripForm, minutes: number | undefined, timeZone: string): { departs: Date; arrives: Date } | undefined {
  if (!form.day || !form.leaves) return undefined;
  const departs = momentAt(form.day, form.leaves, timeZone);
  if (form.arrives) return { departs, arrives: nextTime(new Date(departs.getTime() + 60_000), form.arrives, timeZone) };
  return minutes === undefined ? undefined : { departs, arrives: new Date(departs.getTime() + minutes * 60_000) };
}

/** What the server needs, or undefined while something is missing. */
export function inputOf(form: TripForm, times: { departs: Date; arrives: Date } | undefined, timeZone: string): TripInput | undefined {
  const seatPrice = amount(form.seatPrice);
  const wholeVehiclePrice = amount(form.vanPrice);
  if (!form.from || !form.to || !times || !form.vehicleId) return undefined;
  if ((form.mode !== "PRIVATE_ONLY" && !seatPrice) || (form.mode !== "SEAT_ONLY" && !wholeVehiclePrice)) return undefined;
  const stops: TripInput["stops"] = [];
  for (const { place, time, kind } of form.stops) {
    if (!place || !time) return undefined;
    stops.push({ placeId: place.id, kind, at: nextTime(times.departs, time, timeZone).toISOString() });
  }
  return {
    fromId: form.from.id,
    toId: form.to.id,
    departsAt: times.departs.toISOString(),
    arrivesAt: times.arrives.toISOString(),
    stops: stops.sort((a, b) => a.at.localeCompare(b.at)),
    vehicleId: form.vehicleId,
    mode: form.mode,
    ...(form.mode !== "PRIVATE_ONLY" && seatPrice && { seatPrice }),
    ...(form.mode !== "SEAT_ONLY" && wholeVehiclePrice && { wholeVehiclePrice }),
    acceptsTransfers: form.transfers,
    ...(form.description.trim() && { description: form.description.trim() }),
  };
}

/** The most that one trip can bring, in whole cents, and what is left after commission. */
export function earnings(form: TripForm, seats: number, percent: number) {
  const bySeats = form.mode === "PRIVATE_ONLY" ? 0 : (amount(form.seatPrice) ?? 0) * seats;
  const sum = form.mode === "PRIVATE_ONLY" ? (amount(form.vanPrice) ?? 0) : bySeats;
  return { sum, ...shares(sum, percent) };
}

/** What the platform keeps and what the company gets, in whole cents. */
export function shares(sum: number, percent: number) {
  const commission = Math.round(sum * percent) / 100;
  return { commission, rest: Math.round((sum - commission) * 100) / 100 };
}
