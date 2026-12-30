import { api, useCarSharing, useChange, useCompany, useDriverProfile, useVehicles, type Vehicle } from "@marketplace/web-core";
import { type Registration, type Step, toSend } from "./registration";

/** `data` is missing until everything is loaded. */
export function useRegistration() {
  const company = useCompany();
  const driver = useDriverProfile();
  const sharing = useCarSharing();
  const vehicles = useVehicles(Boolean(company.data));
  const all = [company, driver, sharing, ...(company.data ? [vehicles] : [])];
  // Someone can drive for another company. That is not the driver of the own cars.
  const own = driver.data && driver.data.company === company.data?.displayName ? driver.data : null;
  const data: Registration | undefined =
    sharing.data && company.data !== undefined && driver.data !== undefined && (!company.data || vehicles.data)
      ? { company: company.data, driver: own, vehicles: vehicles.data ?? [], sharing: sharing.data }
      : undefined;
  return {
    data,
    error: all.find((query) => query.error)?.error,
    retry: () => Promise.all(all.map((query) => query.refetch())),
    worksElsewhere: Boolean(driver.data && !own && company.data),
  };
}

function send(step: Step, car: Vehicle | undefined): Promise<unknown> {
  const id = car?.id ?? "";
  switch (step) {
    case "company":
      return api.POST("/api/v1/owner/submit");
    case "driver":
      return api.POST("/api/v1/driver/submit");
    case "person":
      return api.POST("/api/v1/car-sharing/owner/submit");
    case "vehicle":
      return api.POST("/api/v1/vehicles/{id}/submit", { params: { path: { id } } });
    case "car":
      return api.POST("/api/v1/car-sharing/cars/{vehicleId}/submit", { params: { path: { vehicleId: id } } });
  }
}

/** Sends everything that is ready. When one step fails, the next try goes on from there. */
export const useSend = () =>
  useChange(async ({ registration, car }: { registration: Registration; car?: Vehicle }) => {
    for (const step of toSend(registration, car)) await send(step, car);
  });
