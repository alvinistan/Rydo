import type { components } from "@marketplace/api-client";
import { api } from "@marketplace/web-core";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";

type Schemas = components["schemas"];
export type Opening = Schemas["CarSharingOpening"];
export type Approval = Schemas["CarSharingApproval"];
export type ApprovalInput = Schemas["CarSharingApprovalInput"];

const KEY = ["car-sharing-opening"];
const ROOT = "/api/v1/admin/car-sharing";

export function useOpening() {
  return useQuery({
    queryKey: KEY,
    queryFn: async ({ signal }) => {
      const { data } = await api.GET(`${ROOT}/opening`, { signal });
      if (!data) throw new Error("The approvals came back empty");
      return data;
    },
    retry: false,
  });
}

export type Change = { kind: "open"; open: boolean } | { kind: "record"; body: ApprovalInput } | { kind: "end"; id: string; reason: string };

export function useChangeOpening() {
  const client = useQueryClient();
  return useMutation({ mutationFn: send, onSettled: () => client.invalidateQueries({ queryKey: KEY }) });
}

async function send(change: Change): Promise<unknown> {
  switch (change.kind) {
    case "open":
      return api.PUT(`${ROOT}/opening`, { body: { open: change.open } });
    case "record":
      return api.POST(`${ROOT}/approvals`, { body: change.body });
    case "end":
      return api.POST(`${ROOT}/approvals/{id}/end`, { params: { path: { id: change.id } }, body: { reason: change.reason } });
  }
}
