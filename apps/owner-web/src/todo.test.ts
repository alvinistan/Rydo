import { expect, it } from "vitest";
import type { Company, Vehicle } from "@marketplace/web-core";
import { todos } from "./todo";

const TODAY = "2026-12-30";
const company = { status: "VERIFIED", bankAccounts: [{ status: "VERIFIED" }] } as Company;
const vehicle = {
  id: "v1",
  verificationStatus: "VERIFIED",
  drivers: [{ role: "PRIMARY", current: true }],
  documents: [{ type: "INSURANCE", status: "ACCEPTED", expiresOn: "2027-06-30" }],
} as unknown as Vehicle;
const kinds = (c: Company | null, v: Vehicle[]) => todos(c, v, TODAY).map((todo) => todo.kind);

it("asks to register first", () => {
  expect(kinds(null, [])).toEqual(["register"]);
});

it("asks for papers, a bank account and a vehicle", () => {
  expect(kinds({ status: "DRAFT", bankAccounts: [] } as unknown as Company, [])).toEqual(["company", "bank", "firstVehicle"]);
});

it("asks for another bank account when the only one was refused", () => {
  expect(kinds({ ...company, bankAccounts: [{ status: "REJECTED" }] } as Company, [vehicle])).toEqual(["bank"]);
});

it("has nothing to say when everything is in order", () => {
  expect(kinds(company, [vehicle])).toEqual([]);
});

it("asks for a main driver, and does not count an earlier one", () => {
  expect(kinds(company, [{ ...vehicle, drivers: [{ role: "PRIMARY", current: false }, { role: "BACKUP", current: true }] } as unknown as Vehicle])).toEqual(["driver"]);
});

it("warns 30 days before a paper ends, until a new one waits for its check", () => {
  const ending = (expiresOn: string, status: string) => [{ ...vehicle, documents: [{ type: "INSURANCE", status, expiresOn }] } as unknown as Vehicle];
  expect(kinds(company, ending("2027-01-29", "ACCEPTED"))).toEqual(["paper"]);
  expect(kinds(company, ending("2027-01-30", "ACCEPTED"))).toEqual([]);
  expect(kinds(company, ending("2026-12-01", "EXPIRED"))).toEqual(["paper"]);
  expect(kinds(company, ending("2027-01-01", "PENDING"))).toEqual([]);
});
