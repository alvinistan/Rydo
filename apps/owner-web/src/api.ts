import type { components, paths } from "@marketplace/api-client";
import { api, fileBody } from "@marketplace/web-core";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";

type Schemas = components["schemas"];
export type Company = Schemas["Company"];
export type Vehicle = Schemas["Vehicle"];
export type VehicleInput = Schemas["VehicleInput"];
export type Driver = Schemas["Driver"];
export type DriverProfile = Schemas["DriverProfile"];
export type Paper = Schemas["Document"];
export type SeatPlace = Schemas["VehicleSeatInput"];
export type PhotoView = Vehicle["photos"][number];

const COMPANY = ["company"];
const VEHICLES = ["vehicles"];
const DRIVERS = ["drivers"];
const ME_AS_DRIVER = ["driver-profile"];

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

/** The owner as a driver of the own company. */
export const useDriverProfile = () =>
  useQuery<DriverProfile | null>({
    queryKey: ME_AS_DRIVER,
    queryFn: async ({ signal }) => (await api.GET("/api/v1/driver/profile", { signal })).data ?? null,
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
    onSuccess: () => Promise.all([COMPANY, VEHICLES, DRIVERS, ME_AS_DRIVER].map((queryKey) => queries.invalidateQueries({ queryKey }))),
  });
}

export const sendCompanyPaper = (type: paths["/api/v1/owner/documents"]["post"]["parameters"]["query"]["type"], file: File) =>
  api.POST("/api/v1/owner/documents", { params: { query: { type } }, ...fileBody(file) });

export function hasCode(error: unknown, code: string) {
  return typeof error === "object" && error !== null && "code" in error && error.code === code;
}
