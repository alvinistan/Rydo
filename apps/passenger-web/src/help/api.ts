import type { components } from "@marketplace/api-client";
import type { PillTone } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { api, useSessionStatus } from "@marketplace/web-core";
import { useQuery, useQueryClient } from "@tanstack/react-query";

export type Ticket = components["schemas"]["HelpTicket"];

/** What a passenger can choose. The others come from drivers and the emergency button. */
export const topics = {
  BOOKING: "topicBooking",
  PAYMENT: "topicPayment",
  DRIVER_OR_VAN: "topicDriver",
  LOST_ITEM: "topicLost",
  OTHER: "topicOther",
} as const satisfies Partial<Record<Ticket["topic"], MessageKey>>;

/** About the other person of a booking of a shared car. */
export const reports = {
  UNSAFE_DRIVING: "safeUnsafe",
  RUDE: "safeRude",
  DIFFERENT_CAR: "safeCar",
  MORE_MONEY: "safeMoney",
  OTHER: "topicOther",
} as const satisfies Partial<Record<Ticket["topic"], MessageKey>>;

const names: Partial<Record<Ticket["topic"], MessageKey>> = { ...topics, ...reports };

export const topicName = (topic: Ticket["topic"]): MessageKey => names[topic] ?? "topicEmergency";

export const states = {
  OPEN: ["helpWaiting", "wait"],
  ANSWERED: ["helpAnswered", "good"],
  CLOSED: ["helpClosed", "plain"],
} as const satisfies Record<Ticket["status"], [MessageKey, PillTone]>;

export const errors = { TOO_MANY_OPEN: "errorTooManyOpen", HELP_CLOSED: "helpClosedHelp", HELP_NOT_FOUND: "notFoundTitle" } as const;

export const useTickets = () =>
  useQuery({
    queryKey: ["help"],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/help", { params: { query: { side: "PASSENGER" } }, signal })).data ?? [],
    enabled: useSessionStatus() === "in",
  });

export const useTicket = (id: string) =>
  useQuery({
    queryKey: ["help", id],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/help/{id}", { params: { path: { id } }, signal })).data,
    refetchInterval: 15_000,
  });

/** Keeps what the server answered, and loads the list again. */
export function useKeep() {
  const queries = useQueryClient();
  return ({ data }: { data?: Ticket }) => {
    if (data) queries.setQueryData(["help", data.id], data);
    return queries.invalidateQueries({ queryKey: ["help"], exact: true });
  };
}
