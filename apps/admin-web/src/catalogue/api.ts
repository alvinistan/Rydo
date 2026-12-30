import type { components } from "@marketplace/api-client";
import { api } from "@marketplace/web-core";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";

type Schemas = components["schemas"];
export type Catalogue = Schemas["VehicleCatalogue"];
export type Brand = Schemas["VehicleBrand"];
export type Model = Schemas["VehicleModel"];
export type Variant = Schemas["VehicleVariant"];
export type Category = Schemas["VehicleCategory"];
export type Feature = Schemas["VehicleFeature"];

/** What a finished form sends. An id is there when an existing entry is changed. */
export type Change =
  | { kind: "brand"; id?: string; body: Schemas["VehicleBrandInput"] }
  | { kind: "model"; id?: string; body: Schemas["VehicleModelInput"] }
  | { kind: "variant"; id?: string; body: Schemas["VehicleVariantInput"] }
  | { kind: "category"; id?: string; body: Schemas["VehicleCategoryInput"] }
  | { kind: "feature"; id?: string; body: Schemas["VehicleFeatureInput"] };

const KEY = ["vehicle-catalogue"];
const ROOT = "/api/v1/admin/vehicle-catalogue";

export function useCatalogue() {
  return useQuery({
    queryKey: KEY,
    queryFn: async ({ signal }) => {
      const { data } = await api.GET(ROOT, { signal });
      if (!data) throw new Error("The catalogue came back empty");
      return data;
    },
    retry: false,
  });
}

export function useSaveChange() {
  const client = useQueryClient();
  return useMutation({ mutationFn: send, onSuccess: () => client.invalidateQueries({ queryKey: KEY }) });
}

async function send(change: Change): Promise<unknown> {
  const params = { path: { id: change.id ?? "" } };
  switch (change.kind) {
    case "brand":
      return change.id
        ? api.PUT(`${ROOT}/brands/{id}`, { params, body: change.body })
        : api.POST(`${ROOT}/brands`, { body: change.body });
    case "model":
      return change.id
        ? api.PUT(`${ROOT}/models/{id}`, { params, body: change.body })
        : api.POST(`${ROOT}/models`, { body: change.body });
    case "variant":
      return change.id
        ? api.PUT(`${ROOT}/variants/{id}`, { params, body: change.body })
        : api.POST(`${ROOT}/variants`, { body: change.body });
    case "category":
      return change.id
        ? api.PUT(`${ROOT}/categories/{id}`, { params, body: change.body })
        : api.POST(`${ROOT}/categories`, { body: change.body });
    case "feature":
      return change.id
        ? api.PUT(`${ROOT}/features/{id}`, { params, body: change.body })
        : api.POST(`${ROOT}/features`, { body: change.body });
  }
}
