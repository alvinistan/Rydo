import type { components } from "@marketplace/api-client";
import type { PillTone } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { api } from "@marketplace/web-core";
import { useQuery } from "@tanstack/react-query";

type Schemas = components["schemas"];
export type Offer = Schemas["TripOffer"];
export type Seat = Schemas["TripSeat"];
export type Detail = Schemas["TripOfferDetail"];
export type Booking = Schemas["Booking"];
export type BookingMove = Schemas["BookingMove"];
export type TicketHold = Schemas["TicketHold"];
export type HireRequest = Schemas["HireRequest"];
export type Quote = Schemas["HireQuote"];

/** The version of the text "noticeText". The server accepts only the current one. */
export const TRANSFER_NOTICE = "2026-12";

export const bookingErrors = {
  SEAT_TAKEN: "errorSeatTaken",
  LADIES_SEAT: "whoWomanNeeded",
  TRIP_NOT_ON_SALE: "errorTripGone",
  SEATS_NOT_SOLD: "errorTripGone",
  TOO_MANY_UNPAID: "errorManyUnpaid",
  PAYMENTS_NOT_AVAILABLE: "payNotYet",
  BOOKING_NOT_PAYABLE: "payOver",
  CASH_NOT_ALLOWED: "errorCashOff",
  TOO_MANY_CASH: "errorCashMany",
  VAN_NOT_FREE: "errorVanGone",
  QUOTE_GONE: "errorVanGone",
  TOO_MANY_PASSENGERS: "errorVanSmall",
  REQUEST_BEING_PAID: "errorHirePaying",
  REQUEST_ENDED: "errorHireEnded",
  TOO_MANY_REQUESTS_OPEN: "errorHireMany",
  TIMES_WRONG: "errorHireTime",
  SAME_PLACE: "goPlaces",
} as const satisfies Record<string, MessageKey>;

export function useOffer(id: string) {
  return useQuery({
    queryKey: ["offer", id],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/trips/{id}/offer", { params: { path: { id } }, signal })).data,
    // Others book at the same time.
    refetchInterval: 15_000,
    retry: false,
  });
}

export function useHireRequest(id: string) {
  return useQuery({
    queryKey: ["hire-requests", id],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/private-hires/requests/{id}", { params: { path: { id } }, signal })).data,
    // Owners may answer at any time.
    refetchInterval: 15_000,
    retry: false,
  });
}

/** Extra charges of a hired van, the newest first. */
export function useCharges(booking: string, enabled = true) {
  return useQuery({
    queryKey: ["charges", booking],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/bookings/{id}/additional-charges", { params: { path: { id: booking } }, signal })).data ?? [],
    // The company may ask at any time during the trip.
    refetchInterval: 30_000,
    enabled,
    retry: false,
  });
}

/** The stops near the places that were searched for, or else the first and the last. */
export function chosenStops({ offer, stops }: Detail, params: URLSearchParams) {
  const find = (kind: Detail["stops"][number]["kind"], id: string | null) => stops.find((stop) => stop.kind === kind && stop.id === id);
  return { on: find("PICKUP", params.get("on")) ?? offer.pickup, off: find("DROPOFF", params.get("off")) ?? offer.dropoff };
}

/** What a held ticket is, and the colour for it. */
export const holdStates = {
  HELD: ["holdHeld", "wait"],
  USED: ["holdUsed", "plain"],
  REFUNDED: ["holdRefunded", "plain"],
  EXPIRED: ["holdExpired", "plain"],
} as const satisfies Record<TicketHold["status"], [MessageKey, PillTone]>;

export const useTicketHolds = () =>
  useQuery({ queryKey: ["ticket-holds"], queryFn: async ({ signal }) => (await api.GET("/api/v1/ticket-holds", { signal })).data ?? [] });

export const useBookings = () =>
  useQuery({ queryKey: ["bookings"], queryFn: async ({ signal }) => (await api.GET("/api/v1/bookings", { signal })).data ?? [] });

export function useBooking(id: string) {
  return useQuery({
    queryKey: ["booking", id],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/bookings/{id}", { params: { path: { id } }, signal })).data,
    retry: false,
  });
}
