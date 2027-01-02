import { api } from "@marketplace/web-core";
import { useQuery } from "@tanstack/react-query";
import { useTranslation } from "react-i18next";
import type { CarBooking, Choices, OfferDetail, Plan, Ride } from "./rides";

// Under the key of the registration, so that every change of the owner loads them again.
const key = (...parts: unknown[]) => ["car-sharing-owner", ...parts];

export const useCarSharingOpen = () =>
  useQuery({
    queryKey: ["car-sharing-status"],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/car-sharing/status", { signal })).data?.open ?? false,
    retry: false,
  });

/** One shared car for passengers. Others book at the same time. */
export const useCarOffer = (id: string) =>
  useQuery<OfferDetail | null>({
    queryKey: ["car-offer", id],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/car-sharing/trips/{id}", { params: { path: { id } }, signal })).data ?? null,
    refetchInterval: 15_000,
    retry: false,
  });

export const useCarBookings = () =>
  useQuery<CarBooking[]>({ queryKey: ["car-bookings"], queryFn: async ({ signal }) => (await api.GET("/api/v1/car-sharing/bookings", { signal })).data ?? [], retry: false });

export const useCarBooking = (id: string) =>
  useQuery<CarBooking | null>({
    queryKey: ["car-bookings", id],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/car-sharing/bookings/{id}", { params: { path: { id } }, signal })).data ?? null,
    retry: false,
  });

export const useCarEarnings = () =>
  useQuery({ queryKey: key("earnings"), queryFn: async ({ signal }) => (await api.GET("/api/v1/car-sharing/owner/earnings", { signal })).data ?? null, retry: false });

/** The next payout and the earlier ones. */
export const useCarPayouts = () =>
  useQuery({ queryKey: key("payouts"), queryFn: async ({ signal }) => (await api.GET("/api/v1/car-sharing/owner/payouts", { signal })).data ?? null, retry: false });

export const useCarPayout = (id: string) =>
  useQuery({
    queryKey: key("payouts", id),
    queryFn: async ({ signal }) => (await api.GET("/api/v1/car-sharing/owner/payouts/{id}", { params: { path: { id } }, signal })).data ?? null,
    retry: false,
  });

/** Who has paid for a seat on my trip. */
export const useRidePeople = (id: string) =>
  useQuery({
    queryKey: key("trips", id, "people"),
    queryFn: async ({ signal }) => (await api.GET("/api/v1/car-sharing/owner/trips/{id}/passengers", { params: { path: { id } }, signal })).data ?? [],
    retry: false,
  });

export const useRideNumbers = (id: string) =>
  useQuery({
    queryKey: key("trips", id, "numbers"),
    queryFn: async ({ signal }) => (await api.GET("/api/v1/car-sharing/owner/trips/{id}/passenger-summary", { params: { path: { id } }, signal })).data,
    retry: false,
  });

/** The seats of my trip. Somebody may be booking one right now. */
export const useRideSeats = (id: string) =>
  useQuery({
    queryKey: key("trips", id, "seats"),
    queryFn: async ({ signal }) => (await api.GET("/api/v1/car-sharing/owner/trips/{id}/seats", { params: { path: { id } }, signal })).data ?? [],
    refetchInterval: 15_000,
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

/** "Seat 1" or "Seats 1, 2" */
export function useSeatsText() {
  const { t } = useTranslation();
  return (labels: string[]) => (labels.length === 1 ? t("seatOne", { label: labels[0] }) : t("seatMany", { labels: labels.join(", ") }));
}
