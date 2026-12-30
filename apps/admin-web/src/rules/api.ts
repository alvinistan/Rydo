import { api } from "@marketplace/web-core";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import type { Changes, Rule } from "./rules";

const KEY = ["business-rules"];
const ROOT = "/api/v1/admin/business-rules";

export function useRules() {
  return useQuery<Rule[]>({
    queryKey: KEY,
    queryFn: async ({ signal }) => (await api.GET(ROOT, { signal })).data ?? [],
    retry: false,
  });
}

export function useChangeRules() {
  const queries = useQueryClient();
  return useMutation({
    mutationFn: async (body: Changes) => (await api.POST(ROOT, { body })).data,
    onSuccess: (rules) => queries.setQueryData(KEY, rules),
  });
}

export function useRemoveRule() {
  const queries = useQueryClient();
  return useMutation({
    mutationFn: (id: string) => api.DELETE(`${ROOT}/{id}`, { params: { path: { id } } }),
    onSettled: () => queries.invalidateQueries({ queryKey: KEY }),
  });
}
