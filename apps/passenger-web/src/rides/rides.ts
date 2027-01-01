import type { components } from "@marketplace/api-client";
import type { MessageKey } from "@marketplace/localization";
import { amount, clockTime, momentAt, nextTime } from "@marketplace/shared-types";
import type { Place } from "@marketplace/web-core";

type Schemas = components["schemas"];
export type Ride = Schemas["CarTrip"];
export type Journey = Schemas["CarJourney"];
export type Plan = Schemas["CarTripPlan"];
export type PlanInput = Schemas["CarTripPlanInput"];
export type Choices = Schemas["CarTripChoices"];
export type Offer = Schemas["CarOffer"];
export type OfferDetail = Schemas["CarOfferDetail"];
export type CarBooking = Schemas["CarBooking"];
export type Wish = Offer["wishes"][number];
type Problem = NonNullable<Ride["problem"]>;

export const wishes = { NO_SMOKING: "rideNoSmoking", PETS_WELCOME: "ridePets", QUIET: "rideQuiet", WOMEN_ONLY: "rideWomen" } as const satisfies Record<Wish, MessageKey>;
export const wishList = Object.keys(wishes) as Wish[];

export const problems = {
  IN_THE_PAST: "errorRidePast",
  CLOSED: "errorRideClosed",
  OWNER_NOT_APPROVED: "errorRideOwner",
  CAR_NOT_APPROVED: "errorRideCar",
  CAR_PAPERS_END: "errorRidePapers",
  DRIVER_NOT_APPROVED: "errorRideDriver",
  LICENCE_ENDS: "errorRideLicence",
  DRIVER_AWAY: "errorRideAway",
  BUSY: "errorRideBusy",
  TOO_MANY_SEATS: "errorRideSeats",
  DETOUR_TOO_LONG: "errorRideDetour",
  PRICE_TOO_LOW: "errorRideLow",
  PRICE_TOO_HIGH: "errorRideHigh",
} as const satisfies Record<Problem, MessageKey>;

/** Exact minutes say more than anybody promised, so long times are in hours. */
export const answerTime = (minutes: number) =>
  minutes < 90 ? ({ unit: "profileMinutes", count: Math.max(1, minutes) } as const) : ({ unit: "profileHours", count: Math.round(minutes / 60) } as const);

export const rideErrors: Record<string, MessageKey> = {
  ...Object.fromEntries(Object.entries(problems).map(([problem, text]) => [`CAR_TRIP_${problem}`, text])),
  RETURN_TOO_EARLY: "errorRideBack",
  STOPS_WRONG: "errorRideStops",
  TIMES_WRONG: "errorTripTimes",
  SAME_PLACE: "errorTripSamePlace",
  PLACE_UNKNOWN: "errorTripPlace",
  TRIP_STATUS_WRONG: "errorTripChanged",
  TRIP_NOT_POSSIBLE: "errorTripChanged",
  TRIP_NOT_FOUND: "notFoundTitle",
  PLAN_NOT_FOUND: "notFoundTitle",
  VEHICLE_NOT_FOUND: "errorRideCarNone",
  SERVICE_DATES_WRONG: "errorServiceDates",
  REGISTRATION_INCOMPLETE: "errorRideUnregistered",
  NO_COMPANY: "errorRideUnregistered",
  COMPANY_SUSPENDED: "errorSuspended",
  PLACE_TOO_FAR: "errorPlaceFar",
  PLACE_THERE: "errorPlaceThere",
  PLACE_ASKED: "errorPlaceAsked",
  TOO_MANY_PLACES: "errorPlaceMany",
  PLACE_ANSWERED: "errorPlaceAnswered",
  TRIP_NOT_ON_SALE: "rideGone",
  OWN_TRIP: "errorRideOwn",
  CAR_TRIP_SEATS_BOOKED: "errorRideSold",
  TRIP_HAS_BOOKINGS: "errorRideKept",
  TRIP_HAS_PASSENGERS: "errorRidePaid",
  TRIP_HAS_NO_PASSENGERS: "errorGoNobody",
  TOO_EARLY_TO_START: "errorGoEarly",
  TOO_EARLY_TO_FINISH: "errorGoFinishEarly",
  PASSENGERS_CHANGED: "errorGoChanged",
  BOARDING_CLOSED: "errorBoarding",
  TICKET_USED: "errorTicketUsed",
  TICKET_CANCELLED: "errorTicketCancelled",
};

export const carBookingErrors = {
  SEAT_TAKEN: "errorSeatTaken",
  TRIP_NOT_ON_SALE: "rideGone",
  CAR_SHARING_CLOSED: "rideClosedTitle",
  CAR_SHARING_BARRED: "errorRideBarred",
  OWN_TRIP: "errorRideOwn",
  PRICE_CHANGED: "errorRidePrice",
  OFFER_NOT_AGREED: "errorOfferOver",
  OFFER_NOT_FOUND: "errorOfferOver",
  OFFER_BOOKED: "errorOfferBooked",
  OFFER_SEATS_WRONG: "errorOfferCount",
  WOMEN_ONLY: "rideAllWomenNeeded",
  TOO_MANY_UNPAID: "errorManyUnpaid",
  PAYMENTS_NOT_AVAILABLE: "payNotYet",
  BOOKING_NOT_PAYABLE: "payOver",
} as const satisfies Record<string, MessageKey>;

/** Where this passenger can get on and off. */
export const pickups = ({ stops }: OfferDetail) => stops.filter((stop) => stop.pickup);
export const dropoffs = ({ stops }: OfferDetail) => stops.filter((stop) => stop.dropoff);

/** From one hour before departure until the owner has finished the trip. Without passengers there is nothing to do. */
export const isRunning = (ride: Pick<Ride, "status" | "bookedSeats" | "startsFrom">, now: Date) =>
  ride.status === "IN_PROGRESS" || (ride.status === "PUBLISHED" && ride.bookedSeats > 0 && new Date(ride.startsFrom) <= now);

/** Days of a weekly trip are on the page of that trip. Only when they are running or over do they stand on their own. */
export function groupRides(rides: Ride[], now: Date) {
  const over = (ride: Ride) => !isRunning(ride, now) && (ride.status === "COMPLETED" || (ride.status !== "DRAFT" && new Date(ride.arrivesAt) < now));
  const open = rides.filter((ride) => ride.status !== "CANCELLED");
  return {
    coming: open.filter((ride) => !over(ride) && (!ride.planId || isRunning(ride, now))),
    finished: open.filter(over).reverse(),
  };
}

/** The trip that the owner thinks of next, also a day of a weekly trip. */
export const nextRide = (rides: Ride[], now: Date) =>
  rides.find((ride) => ride.status === "IN_PROGRESS" || (ride.status === "PUBLISHED" && (isRunning(ride, now) || new Date(ride.departsAt) > now)));

// ---- the form

export interface StopRow {
  key: number;
  place: Place | undefined;
  time: string;
  pickup: boolean;
  dropoff: boolean;
}

export interface RideForm {
  from: Place | undefined;
  to: Place | undefined;
  /** For a weekly trip the first day. */
  day: string;
  leaves: string;
  /** Empty while the estimate of the road is used. */
  arrives: string;
  stops: StopRow[];
  often: "ONCE" | "RETURN" | "WEEKLY";
  backDay: string;
  backLeaves: string;
  weekdays: number[];
  /** Empty: no last day. */
  until: string;
  vehicleId: string;
  seats: string;
  detour: string;
  bags: string;
  bagKg: string;
  wishes: Wish[];
  price: string;
  negotiable: boolean;
}

export const emptyRide: RideForm = {
  from: undefined,
  to: undefined,
  day: "",
  leaves: "",
  arrives: "",
  stops: [],
  often: "ONCE",
  backDay: "",
  backLeaves: "",
  weekdays: [],
  until: "",
  vehicleId: "",
  seats: "",
  detour: "5",
  bags: "1",
  bagKg: "20",
  wishes: [],
  price: "",
  negotiable: true,
};

/** A whole number in this range, or undefined. */
export function whole(text: string, from: number, to: number): number | undefined {
  const number = Number(text);
  return /^\d+$/.test(text.trim()) && number >= from && number <= to ? number : undefined;
}

const minute = 60_000;

/** Departure and arrival. An arrival before the departure on the clock is on the next day. */
export function timesOf(form: RideForm, roadMinutes: number | undefined, timeZone: string): { departs: Date; arrives: Date } | undefined {
  if (!form.day || !form.leaves) return undefined;
  const departs = momentAt(form.day, form.leaves, timeZone);
  if (form.arrives) return { departs, arrives: nextTime(new Date(departs.getTime() + minute), form.arrives, timeZone) };
  return roadMinutes === undefined ? undefined : { departs, arrives: new Date(departs.getTime() + Math.max(1, roadMinutes) * minute) };
}

/** What the server needs, or undefined while something is missing. */
export function journeyOf(form: RideForm, times: { departs: Date; arrives: Date } | undefined, mostSeats: number, timeZone: string): Journey | undefined {
  const seats = whole(form.seats, 1, mostSeats);
  const seatPrice = amount(form.price);
  const detourKm = whole(form.detour, 0, 1000);
  const bags = whole(form.bags, 0, 20);
  const bagKg = form.bagKg.trim() ? whole(form.bagKg, 1, 100) : undefined;
  if (!form.from || !form.to || form.from.id === form.to.id || !times || !form.vehicleId || !seats || !seatPrice) return undefined;
  if (detourKm === undefined || bags === undefined || (form.bagKg.trim() && !bagKg)) return undefined;
  const stops: Journey["stops"] = [];
  for (const { place, time, pickup, dropoff } of form.stops) {
    if (!place || !time || (!pickup && !dropoff)) return undefined;
    stops.push({ placeId: place.id, pickup, dropoff, minutes: Math.round((nextTime(times.departs, time, timeZone).getTime() - times.departs.getTime()) / minute) });
  }
  return {
    fromId: form.from.id,
    toId: form.to.id,
    minutes: Math.round((times.arrives.getTime() - times.departs.getTime()) / minute),
    stops: stops.sort((a, b) => a.minutes - b.minutes),
    vehicleId: form.vehicleId,
    seats,
    seatPrice,
    negotiable: form.negotiable,
    detourKm,
    bags,
    ...(bagKg && { bagKg }),
    wishes: form.wishes,
  };
}

export function formOfRide(ride: Ride, day: string, timeZone: string): RideForm {
  const clock = (at: string) => clockTime(new Date(at), timeZone);
  return {
    ...emptyRide,
    from: ride.from,
    to: ride.to,
    day,
    leaves: clock(ride.departsAt),
    arrives: clock(ride.arrivesAt),
    // The start and the end are not stops on the way.
    stops: ride.stops.slice(1, -1).map((stop, key) => ({ key, place: stop.place, time: clock(stop.at), pickup: stop.pickup, dropoff: stop.dropoff })),
    vehicleId: ride.vehicleId,
    seats: String(ride.seats),
    detour: String(ride.detourKm),
    bags: String(ride.bags ?? 0),
    bagKg: ride.bagKg?.toString() ?? "",
    wishes: ride.wishes,
    price: String(ride.seatPrice),
    negotiable: ride.negotiable,
  };
}

export function formOfPlan(plan: Plan, timeZone: string): RideForm {
  const { journey } = plan;
  const departs = momentAt(plan.startsOn, plan.leaves, timeZone);
  const clock = (minutes: number) => clockTime(new Date(departs.getTime() + minutes * minute), timeZone);
  const place = (id: string) => plan.places.find((one) => one.id === id);
  return {
    ...emptyRide,
    often: "WEEKLY",
    from: place(journey.fromId),
    to: place(journey.toId),
    day: plan.startsOn,
    until: plan.endsOn ?? "",
    weekdays: plan.weekdays,
    leaves: plan.leaves,
    arrives: clock(journey.minutes),
    stops: journey.stops.map((stop, key) => ({ key, place: place(stop.placeId), time: clock(stop.minutes), pickup: stop.pickup, dropoff: stop.dropoff })),
    vehicleId: journey.vehicleId,
    seats: String(journey.seats),
    detour: String(journey.detourKm),
    bags: String(journey.bags ?? 0),
    bagKg: journey.bagKg?.toString() ?? "",
    wishes: journey.wishes,
    price: String(journey.seatPrice),
    negotiable: journey.negotiable,
  };
}

/** What the owner gets when all seats are sold, in whole cents. */
export function earnings(price: number, seats: number, percent: number) {
  const sum = price * seats;
  const commission = Math.round(sum * percent) / 100;
  return { sum, commission, rest: Math.round((sum - commission) * 100) / 100 };
}

// ---- for passengers

export interface OfferFilters {
  ac: boolean;
  negotiable: boolean;
  noSmoking: boolean;
  /** Large bags that must fit into the car. */
  bags: number;
}

export const fitsOffer = (offer: Offer, filters: OfferFilters) =>
  (!filters.ac || offer.airConditioned) && (!filters.negotiable || offer.negotiable) && (!filters.noSmoking || offer.wishes.includes("NO_SMOKING")) &&
  (filters.bags === 0 || (offer.largeBags ?? 0) >= filters.bags);

export const carName = (offer: Offer) => (offer.year ? `${offer.car}, ${offer.year}` : offer.car);

/** "K. Aravinthan" gives KA. Letters of Tamil and Sinhala keep their vowel signs. */
export const initials = (name: string) => {
  const letters = new Intl.Segmenter(undefined, { granularity: "grapheme" });
  const words = name.split(/\s+/).filter(Boolean);
  return [words[0], words.length > 1 ? words.at(-1) : undefined].map((word) => (word ? [...letters.segment(word)][0]?.segment : "")).join("");
};
