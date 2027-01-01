import type { components, paths } from "@marketplace/api-client";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { fileBody } from "../files";
import { api } from "../session";

type Schemas = components["schemas"];
export type Company = Schemas["Company"];
export type Vehicle = Schemas["Vehicle"];
export type VehicleInput = Schemas["VehicleInput"];
export type Driver = Schemas["Driver"];
export type DriverProfile = Schemas["DriverProfile"];
export type CarOwner = Schemas["CarOwner"];
export type Paper = Schemas["Document"];
export type SeatPlace = Schemas["VehicleSeatInput"];
export type Trip = Schemas["Trip"];
export type TripSeats = Schemas["TripSeats"];
export type SeatTemplate = Schemas["SeatTemplate"];
export type TripInput = Schemas["TripInput"];
export type VanChoice = Schemas["TripVanChoice"];
export type DriverChoice = Schemas["TripDriverChoice"];
export type Service = Schemas["Service"];
export type ServicePlan = Schemas["ServicePlan"];
export type CompanyStop = Schemas["CompanyStop"];
export type PhotoView = Vehicle["photos"][number];

const COMPANY = ["company"];
const VEHICLES = ["vehicles"];
const DRIVERS = ["drivers"];
const TRIPS = ["trips"];
const VANS_FOR_TRIP = ["vans-for-trip"];
const SERVICES = ["services"];
const STOPS = ["stops"];
const ME_AS_DRIVER = ["driver-profile"];
const CAR_SHARING = ["car-sharing-owner"];

/** Null when the person has not registered a company yet. */
export function useCompany() {
  return useQuery<Company | null>({
    queryKey: COMPANY,
    queryFn: async ({ signal }) => {
      try {
        return (await api.GET("/api/v1/owner", { signal })).data ?? null;
      } catch (error) {
        if (hasCode(error, "NO_COMPANY")) return null;
        throw error;
      }
    },
    retry: false,
  });
}

export const useVehicles = (enabled = true) =>
  useQuery<Vehicle[]>({
    queryKey: VEHICLES,
    queryFn: async ({ signal }) => (await api.GET("/api/v1/vehicles", { signal })).data ?? [],
    retry: false,
    enabled,
  });

export const useVehicle = (id: string) =>
  useQuery<Vehicle | null>({
    queryKey: [...VEHICLES, id],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/vehicles/{id}", { params: { path: { id } }, signal })).data ?? null,
    retry: false,
  });

export const useDrivers = (enabled = true) =>
  useQuery<Driver[]>({
    queryKey: DRIVERS,
    queryFn: async ({ signal }) => (await api.GET("/api/v1/drivers", { signal })).data ?? [],
    retry: false,
    enabled,
  });

export const useTrips = (enabled = true) =>
  useQuery<Trip[]>({
    queryKey: TRIPS,
    queryFn: async ({ signal }) => (await api.GET("/api/v1/trips", { signal })).data ?? [],
    retry: false,
    enabled,
  });

export const useTrip = (id: string | undefined) =>
  useQuery<Trip | null>({
    queryKey: [...TRIPS, id],
    queryFn: async ({ signal }) => (id ? ((await api.GET("/api/v1/trips/{id}", { params: { path: { id } }, signal })).data ?? null) : null),
    retry: false,
    enabled: Boolean(id),
  });

export const useServices = (enabled = true) =>
  useQuery<Service[]>({
    queryKey: SERVICES,
    queryFn: async ({ signal }) => (await api.GET("/api/v1/scheduled-services", { signal })).data ?? [],
    retry: false,
    enabled,
  });

/** Vans and drivers with what stops each of them at this time. */
export const useVansForTrip = (times: { departsAt: string; arrivesAt: string } | undefined) =>
  useQuery<VanChoice[]>({
    queryKey: [...VANS_FOR_TRIP, times],
    queryFn: async ({ signal }) => (times ? ((await api.GET("/api/v1/trips/vans", { params: { query: times }, signal })).data ?? []) : []),
    retry: false,
    enabled: Boolean(times),
    placeholderData: (before) => before,
  });

export const useTripSeats = (id: string) =>
  useQuery<TripSeats | undefined>({
    queryKey: [...TRIPS, id, "seats"],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/trips/{id}/seats", { params: { path: { id } }, signal })).data,
    retry: false,
  });

/** Seat layouts to start from, for a van with this many passenger seats. */
export const useSeatTemplates = (seats: number | undefined) =>
  useQuery({
    queryKey: ["seat-templates", seats],
    queryFn: async ({ signal }) => (seats ? ((await api.GET("/api/v1/vehicles/seat-templates", { params: { query: { seats } }, signal })).data ?? []) : []),
    retry: false,
    enabled: Boolean(seats),
    staleTime: Number.POSITIVE_INFINITY,
  });

export const useRoad = (from: string | undefined, to: string | undefined) =>
  useQuery({
    queryKey: ["road", from, to],
    queryFn: async ({ signal }) => (from && to ? ((await api.GET("/api/v1/routes/travel", { params: { query: { from, to } }, signal })).data ?? null) : null),
    retry: false,
    enabled: Boolean(from && to && from !== to),
    staleTime: 5 * 60_000,
  });

export const useCompanyStops = () =>
  useQuery<CompanyStop[]>({ queryKey: STOPS, queryFn: async ({ signal }) => (await api.GET("/api/v1/owner/stops", { signal })).data ?? [], retry: false });

/** The person as a driver, or null. */
export const useDriverProfile = () =>
  useQuery<DriverProfile | null>({
    queryKey: ME_AS_DRIVER,
    queryFn: async ({ signal }) => {
      try {
        return (await api.GET("/api/v1/driver/profile", { signal })).data ?? null;
      } catch (error) {
        if (hasCode(error, "NOT_A_DRIVER")) return null;
        throw error;
      }
    },
    retry: false,
  });

/** The registration for Car Sharing. Its state is DRAFT for people who have not started. */
export const useCarSharing = () =>
  useQuery<CarOwner | null>({
    queryKey: CAR_SHARING,
    queryFn: async ({ signal }) => (await api.GET("/api/v1/car-sharing/owner", { signal })).data ?? null,
    retry: false,
  });

export const useCatalogue = () =>
  useQuery({
    queryKey: ["catalogue"],
    queryFn: async ({ signal }) => {
      const [variants, features] = await Promise.all([
        api.GET("/api/v1/vehicle-catalogue/variants", { signal }),
        api.GET("/api/v1/vehicle-catalogue/features", { signal }),
      ]);
      return { variants: variants.data ?? [], features: features.data ?? [] };
    },
    staleTime: 5 * 60_000,
  });

export const useBanks = () =>
  useQuery({ queryKey: ["banks"], queryFn: async ({ signal }) => (await api.GET("/api/v1/owner/banks", { signal })).data ?? [], staleTime: Infinity });

/** Runs one change and loads everything again that it may touch. */
export function useChange<Input = void, Output = unknown>(change: (input: Input) => Promise<Output>) {
  const queries = useQueryClient();
  return useMutation({
    mutationFn: change,
    // Also after an error, because a change can have several steps.
    onSettled: () => Promise.all([COMPANY, VEHICLES, DRIVERS, TRIPS, SERVICES, VANS_FOR_TRIP, STOPS, ME_AS_DRIVER, CAR_SHARING].map((queryKey) => queries.invalidateQueries({ queryKey }))),
  });
}

export const sendCompanyPaper = (type: paths["/api/v1/owner/documents"]["post"]["parameters"]["query"]["type"], file: File) =>
  api.POST("/api/v1/owner/documents", { params: { query: { type } }, ...fileBody(file) });

export function hasCode(error: unknown, code: string) {
  return typeof error === "object" && error !== null && "code" in error && error.code === code;
}
