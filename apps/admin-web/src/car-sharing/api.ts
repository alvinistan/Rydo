import type { components } from "@marketplace/api-client";
import { api } from "@marketplace/web-core";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";

type Schemas = components["schemas"];
export type Approvals = Schemas["PricingApprovals"];
export type Approval = Schemas["PricingApproval"];
export type ApprovalInput = Schemas["PricingApprovalInput"];

const KEY = ["car-sharing-approvals"];
const ROOT = "/api/v1/admin/car-sharing/approvals";

export function useApprovals() {
  return useQuery({
    queryKey: KEY,
    queryFn: async ({ signal }) => {
      const { data } = await api.GET(ROOT, { signal });
      if (!data) throw new Error("The approvals came back empty");
      return data;
    },
    retry: false,
  });
}

export type Change = { kind: "record"; body: ApprovalInput } | { kind: "end"; id: string; reason: string };

export function useSaveApproval() {
  const client = useQueryClient();
  return useMutation({
    mutationFn: async (change: Change): Promise<unknown> =>
      change.kind === "record"
        ? api.POST(ROOT, { body: change.body })
        : api.POST(`${ROOT}/{id}/end`, { params: { path: { id: change.id } }, body: { reason: change.reason } }),
    onSuccess: () => client.invalidateQueries({ queryKey: KEY }),
  });
}
