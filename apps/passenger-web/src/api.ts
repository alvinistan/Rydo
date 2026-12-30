import type { components } from "@marketplace/api-client";
import type { MessageKey } from "@marketplace/localization";
import { api } from "@marketplace/web-core";
import { useQuery } from "@tanstack/react-query";

type Schemas = components["schemas"];
export type Offer = Schemas["TripOffer"];
export type Seat = Schemas["TripSeat"];
export type Detail = Schemas["TripOfferDetail"];
export type Booking = Schemas["Booking"];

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

/** The stops near the places that were searched for, or else the first and the last. */
export function chosenStops({ offer, stops }: Detail, params: URLSearchParams) {
  const find = (kind: Detail["stops"][number]["kind"], id: string | null) => stops.find((stop) => stop.kind === kind && stop.id === id);
  return { on: find("PICKUP", params.get("on")) ?? offer.pickup, off: find("DROPOFF", params.get("off")) ?? offer.dropoff };
}

export function useBooking(id: string) {
  return useQuery({
    queryKey: ["booking", id],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/bookings/{id}", { params: { path: { id } }, signal })).data,
    retry: false,
  });
}
