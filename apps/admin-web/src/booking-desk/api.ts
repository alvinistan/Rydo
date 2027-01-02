import type { components } from "@marketplace/api-client";
import type { PillTone } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { api } from "@marketplace/web-core";
import { useQuery, useQueryClient } from "@tanstack/react-query";

type Schemas = components["schemas"];
export type Desk = Schemas["DeskBooking"];
export type DeskHold = Schemas["DeskTicketHold"];
export type Trips = Schemas["ChangeTrips"];
export type Trip = Schemas["ChangeTrip"];
export type PersonBooking = Schemas["PersonBooking"];
type Status = Desk["booking"]["status"];

export const errors = {
  FORBIDDEN: "errorAdminOnly",
  BOOKING_NOT_FOUND: "manageNotFound",
  PERSON_NOT_FOUND: "manageNobody",
  PHONE_WRONG: "managePhoneWrong",
  NIC_WRONG: "nicWrong",
  TRIP_NOT_ON_SALE: "errorMoveGone",
  NOT_ENOUGH_SEATS: "errorMoveGone",
  SEAT_TAKEN: "errorMoveGone",
  PRICE_CHANGED: "errorChangePrice",
  MOVE_TOO_LATE: "errorChangeLate",
  HOLD_TOO_LATE: "errorChangeLate",
  CHANGE_NOT_POSSIBLE: "manageNothing",
  BOOKING_STATUS_WRONG: "manageNothing",
  ANSWER_MOVE_FIRST: "manageMoveOpen",
  TOO_LATE_TO_CANCEL: "errorCancelLate",
  REFUND_CHANGED: "errorCancelChanged",
  REFUND_TOO_MUCH: "manageTooMuch",
  TOKEN_USED: "errorTokenUsed",
  TOKEN_EXPIRED: "errorTokenOver",
} as const satisfies Record<string, MessageKey>;

export const bookingStates = {
  PENDING_PAYMENT: ["deskPaying", "wait"],
  CONFIRMED: ["mineConfirmed", "good"],
  COMPLETED: ["tripFinished", "plain"],
  NO_SHOW: ["boardMissed", "bad"],
  CANCELLED: ["mineCancelled", "bad"],
  EXPIRED: ["mineExpired", "plain"],
} as const satisfies Record<Status, [MessageKey, PillTone]>;

export const holdStates = {
  HELD: ["holdHeld", "wait"],
  USED: ["holdUsed", "plain"],
  REFUNDED: ["holdRefunded", "plain"],
  EXPIRED: ["holdExpired", "bad"],
} as const satisfies Record<DeskHold["hold"]["status"], [MessageKey, PillTone]>;

/** Every look is written to the audit log, so nothing is loaded again only because the window got the focus. */
const once = { retry: false, refetchOnWindowFocus: false, refetchOnReconnect: false } as const;

export const useDesk = (reference: string) =>
  useQuery({
    queryKey: ["desk", "booking", reference],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/admin/bookings/{reference}", { params: { path: { reference } }, signal })).data,
    ...once,
  });

export const usePersonBookings = (id: string) =>
  useQuery({
    queryKey: ["desk", "person", id],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/admin/people/{id}/bookings", { params: { path: { id } }, signal })).data,
    ...once,
  });

export const useHolds = () =>
  useQuery({
    queryKey: ["desk", "holds"],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/admin/ticket-holds", { signal })).data ?? [],
    retry: false,
  });

export const usePassengerOfCar = (reference: string) =>
  useQuery({
    queryKey: ["desk", "car-passenger", reference],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/admin/car-sharing/bookings/{reference}/passenger", { params: { path: { reference } }, signal })).data,
    ...once,
  });

export function useFresh() {
  const queries = useQueryClient();
  return () => Promise.all(["desk", "car-bookings", "refunds", "payments", "money"].map((key) => queries.invalidateQueries({ queryKey: [key] })));
}
