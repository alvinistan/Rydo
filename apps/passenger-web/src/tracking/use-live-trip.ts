import type { components } from "@marketplace/api-client";
import { baseUrl } from "@marketplace/web-core";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import { useEffect } from "react";

export type Tracking = components["schemas"]["Tracking"];
export type CarTracking = components["schemas"]["CarTracking"];

/** Reads the trip once and then listens to its live connection. Without one, it asks again every few seconds. */
export function useLiveTrip<T extends Tracking | CarTracking>(key: string, read: (signal: AbortSignal) => Promise<T | undefined>) {
  const client = useQueryClient();
  const query = useQuery({
    queryKey: ["tracking", key],
    queryFn: ({ signal }) => read(signal),
    retry: false,
    staleTime: Infinity,
    gcTime: 0,
    refetchInterval: ({ state }) => (state.status === "error" && state.data ? 10_000 : false),
  });
  const ticket = query.data?.ticket;
  useEffect(() => {
    if (!ticket) return;
    const queryKey = ["tracking", key];
    let again: ReturnType<typeof setTimeout> | undefined;
    const socket = new WebSocket(`${baseUrl.replace(/^http/, "ws")}/api/v1/live`);
    socket.onopen = () => socket.send(ticket);
    socket.onmessage = ({ data }) =>
      client.setQueryData<T>(queryKey, (trip) => trip && { ...trip, now: JSON.parse(data as string) as T["now"] });
    socket.onclose = () => {
      again = setTimeout(() => void client.invalidateQueries({ queryKey }), 5_000);
    };
    return () => {
      clearTimeout(again);
      socket.onclose = null;
      socket.close();
    };
  }, [client, key, ticket]);
  return query;
}
