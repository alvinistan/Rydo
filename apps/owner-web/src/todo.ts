import { isOpen } from "@marketplace/shared-types";
import type { Company, Driver, Vehicle } from "@marketplace/web-core";

export type Todo =
  | { kind: "register" | "company" | "bank" | "firstVehicle"; to: string }
  | { kind: "vehicle" | "driver"; to: string; vehicle: Vehicle }
  | { kind: "paper"; to: string; vehicle: Vehicle; paper: string; date: string };

const WARN_DAYS = 30;

/** What the company must do next, the most basic things first. `today` is a day such as 2026-12-30. */
export function todos(company: Company | null, vehicles: Vehicle[], today: string): Todo[] {
  if (!company) return [{ kind: "register", to: "/registration" }];
  const list: Todo[] = [];
  if (company.carSharingOnly || isOpen(company.status)) list.push({ kind: "company", to: "/registration" });
  if (!company.bankAccounts.some((account) => account.status !== "REJECTED")) list.push({ kind: "bank", to: "/bank-account" });
  if (vehicles.length === 0) list.push({ kind: "firstVehicle", to: "/vehicles" });

  const limit = new Date(`${today}T00:00:00Z`);
  limit.setUTCDate(limit.getUTCDate() + WARN_DAYS);
  const soon = limit.toISOString().slice(0, 10);
  for (const vehicle of vehicles) {
    const to = `/vehicles/${vehicle.id}`;
    if (isOpen(vehicle.verificationStatus)) list.push({ kind: "vehicle", to, vehicle });
    if (!vehicle.drivers.some((driver) => driver.role === "PRIMARY" && driver.current)) list.push({ kind: "driver", to, vehicle });
    if (vehicle.verificationStatus !== "VERIFIED") continue;
    for (const paper of vehicle.documents) {
      // A new paper that waits for its check needs nothing more from the company.
      if (paper.expiresOn && paper.expiresOn <= soon && paper.status !== "PENDING") {
        list.push({ kind: "paper", to, vehicle, paper: paper.type, date: paper.expiresOn });
      }
    }
  }
  return list;
}

/** The van of which this person is the main driver now. */
export const vanOf = (driver: Driver, vehicles: Vehicle[]) =>
  vehicles.find((vehicle) => vehicle.drivers.some((d) => d.driverId === driver.id && d.role === "PRIMARY" && d.current));
