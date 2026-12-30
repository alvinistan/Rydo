import { api } from "@marketplace/web-core";
import { useQuery } from "@tanstack/react-query";
import type { Choices, Plan, Ride } from "./rides";

// Under the key of the registration, so that every change of the owner loads them again.
const key = (...parts: unknown[]) => ["car-sharing-owner", ...parts];

export const useCarSharingOpen = () =>
  useQuery({
    queryKey: ["car-sharing-status"],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/car-sharing/status", { signal })).data?.open ?? false,
    retry: false,
  });

export const useRides = () =>
  useQuery<Ride[]>({ queryKey: key("trips"), queryFn: async ({ signal }) => (await api.GET("/api/v1/car-sharing/owner/trips", { signal })).data ?? [], retry: false });

export const useRide = (id: string) =>
  useQuery<Ride | null>({
    queryKey: key("trips", id),
    queryFn: async ({ signal }) => (await api.GET("/api/v1/car-sharing/owner/trips/{id}", { params: { path: { id } }, signal })).data ?? null,
    retry: false,
  });

export const usePlans = () =>
  useQuery<Plan[]>({ queryKey: key("plans"), queryFn: async ({ signal }) => (await api.GET("/api/v1/car-sharing/owner/plans", { signal })).data ?? [], retry: false });

export const usePlan = (id: string) =>
  useQuery<Plan | null>({
    queryKey: key("plans", id),
    queryFn: async ({ signal }) => (await api.GET("/api/v1/car-sharing/owner/plans/{id}", { params: { path: { id } }, signal })).data ?? null,
    retry: false,
  });

/** Cars with what stops each of them at this time, and the limits that the admin set. */
export const useChoices = (times: { departsAt: string; arrivesAt: string } | undefined) =>
  useQuery<Choices | null>({
    queryKey: key("choices", times),
    queryFn: async ({ signal }) => (times ? ((await api.GET("/api/v1/car-sharing/owner/trip-choices", { params: { query: times }, signal })).data ?? null) : null),
    retry: false,
    enabled: Boolean(times),
    placeholderData: (before) => before,
  });
