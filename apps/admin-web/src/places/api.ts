import type { components } from "@marketplace/api-client";
import { api } from "@marketplace/web-core";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";

type Schemas = components["schemas"];
export type Place = Schemas["AdminPlace"];
export type Places = Schemas["AdminPlaceList"];
export type PlaceInput = Schemas["PlaceInput"];
export type Route = Schemas["AdminRoute"];

const PLACES = ["admin-places"];
const ROUTES = ["admin-routes"];

export function usePlaces() {
  return useQuery({
    queryKey: PLACES,
    queryFn: async ({ signal }) => (await api.GET("/api/v1/admin/places", { signal })).data!,
  });
}

export function useRoutes() {
  return useQuery({
    queryKey: ROUTES,
    queryFn: async ({ signal }) => (await api.GET("/api/v1/admin/routes", { signal })).data!,
  });
}

export function useSavePlace(id: string | undefined) {
  const client = useQueryClient();
  return useMutation({
    mutationFn: (body: PlaceInput) =>
      id
        ? api.PUT("/api/v1/admin/places/{id}", { params: { path: { id } }, body })
        : api.POST("/api/v1/admin/places", { body }),
    // Routes show the names of places.
    onSuccess: () => Promise.all([PLACES, ROUTES].map((queryKey) => client.invalidateQueries({ queryKey }))),
  });
}

export function useSaveRoute() {
  const client = useQueryClient();
  return useMutation({
    mutationFn: (body: Schemas["RouteInput"]) => api.PUT("/api/v1/admin/routes", { body }),
    onSuccess: () => client.invalidateQueries({ queryKey: ROUTES }),
  });
}
