import type { Company, DriverProfile, Vehicle } from "@marketplace/web-core";
import { expect, it } from "vitest";
import { carStatus, endingPapers, missingParts, type Registration, toSend } from "./registration";

const company = { status: "DRAFT", missing: [], bankAccounts: [{ status: "PENDING" }] } as unknown as Company;
const driver = { joined: true, verificationStatus: "DRAFT", missing: [] } as unknown as DriverProfile;
const car = { id: "c1", verificationStatus: "DRAFT", operatingStatus: "ACTIVE", missingDocuments: [], photos: Array(6).fill("FRONT") } as unknown as Vehicle;
const ready: Registration = { company, driver, vehicles: [car], sharing: { status: "DRAFT", emergencyPhone: "+94771234567", cars: [] } };

it("asks for every part at the start and sends nothing", () => {
  const empty: Registration = { company: null, driver: null, vehicles: [], sharing: { status: "DRAFT", cars: [] } };
  expect(missingParts(empty)).toEqual(["about", "licence", "bank"]);
  expect(toSend(empty)).toEqual([]);
});

it("sends the papers before the requests for Car Sharing", () => {
  expect(toSend(ready, car)).toEqual(["company", "driver", "person", "vehicle", "car"]);
});

it("sends only what is still open", () => {
  const later: Registration = {
    ...ready,
    company: { ...company, status: "VERIFIED" },
    driver: { ...driver, verificationStatus: "MORE_INFO" },
    sharing: { ...ready.sharing, status: "PENDING", cars: [{ vehicleId: "c1", status: "PENDING" }] },
  };
  expect(toSend(later, { ...car, verificationStatus: "MORE_INFO" })).toEqual(["driver", "vehicle"]);
});

it("waits for the last photo and for a new bank account after a refusal", () => {
  expect(toSend(ready, { ...car, photos: [] })).toEqual([]);
  expect(missingParts({ ...ready, company: { ...company, bankAccounts: [{ status: "REJECTED" }] } as unknown as Company })).toEqual(["bank"]);
});

it("shows a car as approved only after both checks", () => {
  const verified: Vehicle = { ...car, verificationStatus: "VERIFIED" };
  expect(carStatus(verified, ready.sharing)).toBe("DRAFT");
  expect(carStatus(verified, { ...ready.sharing, cars: [{ vehicleId: "c1", status: "PENDING" }] })).toBe("PENDING");
  expect(carStatus(verified, { ...ready.sharing, cars: [{ vehicleId: "c1", status: "VERIFIED" }] })).toBe("VERIFIED");
});

it("warns about papers that end within a month, until a newer one was sent", () => {
  const paper = (type: string, expiresOn: string, status = "ACCEPTED") => ({ type, expiresOn, status });
  const mine = {
    ...ready,
    driver: { documents: [paper("LICENCE_FRONT", "2027-01-05", "EXPIRED")] },
    vehicles: [
      {
        id: "c1",
        registrationNumber: "CAB-1234",
        documents: [paper("INSURANCE", "2027-02-09"), paper("REVENUE_LICENCE", "2027-01-20"), paper("REVENUE_LICENCE", "2028-01-20", "PENDING"), paper("FITNESS", "2027-02-10")],
      },
      { id: "c2", registrationNumber: "CAC-5678", documents: [paper("INSURANCE", "2027-01-20"), paper("INSURANCE", "2028-01-20", "REJECTED")] },
    ],
  } as unknown as Registration;
  expect(endingPapers(mine, "2027-01-10").map(({ of, type, over }) => [of, type, over])).toEqual([
    ["", "LICENCE_FRONT", true],
    ["CAC-5678", "INSURANCE", false],
    ["CAB-1234", "INSURANCE", false],
  ]);
});
