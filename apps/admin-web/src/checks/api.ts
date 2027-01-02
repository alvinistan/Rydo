import type { components } from "@marketplace/api-client";
import { api } from "@marketplace/web-core";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";

type Schemas = components["schemas"];
export type CompanyCheck = Schemas["CompanyCheck"];
export type VehicleCheck = Schemas["VehicleCheck"];
export type DriverCheck = Schemas["DriverCheck"];
export type CarOwnerCheck = Schemas["CarOwnerCheck"];
export type SharedCarCheck = Schemas["SharedCarCheck"];
export type BankAccountCheck = Schemas["BankAccountCheck"];
export type Paper = Schemas["Document"];
export type HistoryEntry = Schemas["CheckHistoryEntry"];
export type CheckKind = "companies" | "vehicles" | "drivers" | "bank-accounts" | "car-owners" | "shared-cars";

/** One line in a list, the same for everything that is checked. */
export interface Item {
  id: string;
  title: string;
  detail: string;
  status: string;
  /** New papers of something that is approved already. */
  renewal: boolean;
  sentAt: string | undefined;
  companyId?: string;
  /** The day on which a paper ends, when that is soon. */
  paperEnds?: string | undefined;
}

const lists: Record<CheckKind, (signal: AbortSignal) => Promise<Item[]>> = {
  companies: async (signal) =>
    ((await api.GET("/api/v1/admin/owners", { signal })).data ?? []).map((c) => ({
      id: c.id,
      title: c.displayName,
      detail: [c.town, c.phone].filter(Boolean).join(", "),
      status: c.status,
      renewal: false,
      sentAt: c.submittedAt,
    })),
  vehicles: async (signal) =>
    ((await api.GET("/api/v1/admin/vehicles", { signal })).data ?? []).map((v) => ({
      id: v.id,
      title: `${v.title}, ${v.registrationNumber}`,
      detail: v.company,
      status: v.operatingStatus === "SUSPENDED" ? "SUSPENDED" : v.verificationStatus,
      renewal: v.renewal,
      sentAt: v.submittedAt,
      companyId: v.companyId,
      paperEnds: v.paperEnds,
    })),
  drivers: async (signal) =>
    ((await api.GET("/api/v1/admin/drivers", { signal })).data ?? []).map((d) => ({
      id: d.id,
      title: d.fullName,
      detail: d.company,
      status: d.state === "SUSPENDED" ? "SUSPENDED" : d.verificationStatus,
      renewal: d.renewal,
      sentAt: d.submittedAt,
      companyId: d.companyId,
    })),
  "bank-accounts": async (signal) =>
    ((await api.GET("/api/v1/admin/bank-accounts", { signal })).data ?? []).map((b) => ({
      id: b.id,
      title: b.company,
      detail: `${b.bankName}, …${b.lastDigits}`,
      status: b.status,
      renewal: false,
      sentAt: b.sentAt,
    })),
  "car-owners": async (signal) =>
    ((await api.GET("/api/v1/admin/car-sharing/owners", { signal })).data ?? []).map((o) => ({
      id: o.id,
      title: o.name,
      detail: "",
      status: o.status,
      renewal: false,
      sentAt: o.submittedAt,
    })),
  "shared-cars": async (signal) =>
    ((await api.GET("/api/v1/admin/car-sharing/cars", { signal })).data ?? []).map((c) => ({
      id: c.id,
      title: `${c.title}, ${c.registrationNumber}`,
      detail: c.owner,
      status: c.status,
      renewal: false,
      sentAt: c.submittedAt,
    })),
};

export const waits = (item: Item) => item.status === "PENDING" || item.renewal;

export const useDashboard = () =>
  useQuery({ queryKey: ["checks", "dashboard"], queryFn: async ({ signal }) => (await api.GET("/api/v1/admin/dashboard", { signal })).data ?? null, retry: false });

export const useItems = (kind: CheckKind, enabled = true) => useQuery({ queryKey: ["checks", kind], queryFn: ({ signal }) => lists[kind](signal), retry: false, enabled });

/** Every opening is written to the audit log, so nothing is loaded again in the background. */
export const useCheck = <T>(kind: CheckKind, id: string, load: () => Promise<{ data?: T }>) =>
  useQuery<T | null>({
    queryKey: ["check", kind, id],
    queryFn: async () => (await load()).data ?? null,
    retry: false,
    staleTime: Number.POSITIVE_INFINITY,
    gcTime: 0,
  });

export function useDecide<Input, T>(kind: CheckKind, id: string, decide: (input: Input) => Promise<{ data?: T }>) {
  const queries = useQueryClient();
  return useMutation({
    mutationFn: decide,
    onSuccess: async ({ data }) => {
      queries.setQueryData(["check", kind, id], data);
      await queries.invalidateQueries({ queryKey: ["checks"] });
    },
  });
}
