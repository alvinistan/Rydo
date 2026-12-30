import { isBackendReady } from "@marketplace/api-client";
import { useQuery } from "@tanstack/react-query";
import { api, baseUrl } from "./session";


export function useConfig() {
  return useQuery({
    queryKey: ["config"],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/config", { signal })).data,
    staleTime: 5 * 60_000,
    refetchInterval: (query) => (query.state.status === "error" ? 30_000 : false),
  });
}

export function useBackendStatus() {
  const query = useQuery({
    queryKey: ["backend-status"],
    queryFn: ({ signal }) => isBackendReady(baseUrl, signal),
    refetchInterval: 30_000,
    retry: false,
  });
  const state = query.isPending ? "checking" : query.isSuccess && query.data ? "online" : "offline";
  return { state, retry: query.refetch } as const;
}
