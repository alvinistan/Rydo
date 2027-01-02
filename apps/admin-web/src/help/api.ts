import type { components } from "@marketplace/api-client";
import type { PillTone } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { api } from "@marketplace/web-core";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";

export type HelpCase = components["schemas"]["HelpCase"];
export type HelpCaseRow = components["schemas"]["HelpCaseRow"];
type Status = HelpCase["status"];

export const topics = {
  EMERGENCY: "topicEmergency",
  BOOKING: "topicBooking",
  PAYMENT: "topicPayment",
  DRIVER_OR_VAN: "topicDriver",
  LOST_ITEM: "topicLost",
  OTHER: "topicOther",
  BREAKDOWN: "topicBreakdown",
  LATE: "topicLate",
  ROAD_CLOSED: "topicRoad",
  CANNOT_DRIVE: "topicCannotDrive",
  UNSAFE_DRIVING: "safeUnsafe",
  RUDE: "safeRude",
  DIFFERENT_CAR: "safeCar",
  MORE_MONEY: "safeMoney",
} as const satisfies Record<HelpCase["topic"], MessageKey>;

export const states = {
  OPEN: ["caseOpen", "wait"],
  ANSWERED: ["helpAnswered", "good"],
  CLOSED: ["helpClosed", "plain"],
} as const satisfies Record<Status, [MessageKey, PillTone]>;

/** Why no money can go back. Empty while it can. */
export const blocked = {
  POSSIBLE: undefined,
  TRIP_NOT_OVER: "caseNotOver",
  PAID_IN_CASH: "caseCash",
  REFUND_RUNNING: "caseRunning",
  NOTHING_LEFT: "caseNothingLeft",
} as const satisfies Record<NonNullable<HelpCase["complaint"]>["state"], MessageKey | undefined>;

export const errors = {
  FORBIDDEN: "errorAdminOnly",
  HELP_NOT_FOUND: "notFoundTitle",
  HELP_CLOSED: "helpClosed",
  NOT_AN_EMERGENCY: "errorTitle",
  COMPLAINT_TOO_MUCH: "errorComplaintMuch",
  COMPLAINT_REFUND_RUNNING: "caseRunning",
  COMPLAINT_NOTHING_LEFT: "caseNothingLeft",
} as const;

/** Who wrote it. */
export const sides = { PASSENGER: "casePassenger", DRIVER: "caseDriver", CAR_OWNER: "caseOwner" } as const satisfies Record<HelpCase["side"], MessageKey>;

/** Every conversation that is not closed. */
export const WAITING: Status[] = ["OPEN", "ANSWERED"];

/** Often, because the alarm for an emergency starts with it. */
const NEW_EVERY = 10_000;

export const useCases = (status: Status[]) =>
  useQuery({
    queryKey: ["help", "list", status],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/admin/help", { params: { query: { status } }, signal })).data ?? [],
    refetchInterval: NEW_EVERY,
    refetchIntervalInBackground: true,
    retry: false,
  });

export const useCase = (id: string) =>
  useQuery({
    queryKey: ["help", id],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/admin/help/{id}", { params: { path: { id } }, signal })).data ?? null,
    refetchInterval: NEW_EVERY,
    retry: false,
  });

export function useCaseChange<Input>(id: string, change: (input: Input) => Promise<{ data?: HelpCase }>) {
  const queries = useQueryClient();
  return useMutation({
    mutationFn: change,
    onSuccess: ({ data }) => {
      queries.setQueryData(["help", id], data);
      return Promise.all([queries.invalidateQueries({ queryKey: ["help", "list"] }), queries.invalidateQueries({ queryKey: ["checks", "dashboard"] })]);
    },
  });
}
