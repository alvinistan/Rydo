import { isOpen } from "@marketplace/shared-types";
import type { CarOwner, Company, DriverProfile, Vehicle } from "@marketplace/web-core";

/** Everything that a car owner registers. The parts are kept once, also for people who have vans. */
export interface Registration {
  company: Company | null;
  /** The person as the driver of the own cars. */
  driver: DriverProfile | null;
  vehicles: Vehicle[];
  sharing: CarOwner;
}

export type Part = "about" | "licence" | "bank";
const PHOTOS = 6;

/** What the person must still enter before the registration can be sent. */
export function missingParts({ company, driver, sharing }: Registration): Part[] {
  const parts: Part[] = [];
  if (!company || !sharing.emergencyPhone || (isOpen(company.status) && company.missing.length > 0)) parts.push("about");
  if (!driver?.joined || (isOpen(driver.verificationStatus) && driver.missing.length > 0)) parts.push("licence");
  if (!company?.bankAccounts.some((account) => account.status !== "REJECTED")) parts.push("bank");
  return parts;
}

export const carComplete = (car: Vehicle) => !isOpen(car.verificationStatus) || (car.missingDocuments.length === 0 && car.photos.length >= PHOTOS);

const shared = (car: Vehicle, sharing: CarOwner) => sharing.cars.find((c) => c.vehicleId === car.id);

/** One state for the owner: first the check of the car itself, then the one for Car Sharing. */
export function carStatus(car: Vehicle, sharing: CarOwner): string {
  if (car.operatingStatus === "SUSPENDED") return "SUSPENDED";
  if (car.verificationStatus !== "VERIFIED") return car.verificationStatus;
  return shared(car, sharing)?.status ?? "DRAFT";
}

export const carMessage = (car: Vehicle, sharing: CarOwner) => car.message ?? shared(car, sharing)?.message;

export type Step = "company" | "driver" | "person" | "vehicle" | "car";

/** What can be sent for a check now, in the order that the server needs. Nothing while a part is missing. */
export function toSend(state: Registration, car?: Vehicle): Step[] {
  if (missingParts(state).length > 0 || (car && !carComplete(car))) return [];
  const { company, driver, sharing } = state;
  const steps: Step[] = [];
  if (company && isOpen(company.status)) steps.push("company");
  if (driver && isOpen(driver.verificationStatus)) steps.push("driver");
  if (isOpen(sharing.status)) steps.push("person");
  if (car && isOpen(car.verificationStatus)) steps.push("vehicle");
  if (car && isOpen(shared(car, sharing)?.status ?? "DRAFT")) steps.push("car");
  return steps;
}
