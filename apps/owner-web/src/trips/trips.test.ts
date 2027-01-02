import type { Trip, VanChoice } from "@marketplace/web-core";
import { expect, it } from "vitest";
import { amount } from "@marketplace/shared-types";
import { closedIn, earnings, emptyForm, formOf, groupOf, inputOf, kindOf, planOf, sellsFew, timesOf } from "./trips";

const COLOMBO = "Asia/Colombo";
const from = { id: "c", nameEn: "Colombo" };
const to = { id: "j", nameEn: "Jaffna" };
const form = { ...emptyForm, from, to, day: "2027-01-04", leaves: "20:00", seatPrice: "4,500", vanPrice: "65000", vehicleId: "v" };
const trip = {
  status: "PUBLISHED",
  departsAt: "2027-01-04T14:30:00Z",
  arrivesAt: "2027-01-04T22:30:00Z",
  mode: "FLEXIBLE",
  seats: 11,
  seatsBooked: 2,
  from,
  to,
  vehicle: { id: "v" },
  acceptsTransfers: true,
  stops: [
    { id: "1", kind: "PICKUP", place: from, at: "2027-01-04T14:30:00Z" },
    { id: "2", kind: "DROPOFF", place: to, at: "2027-01-04T22:30:00Z" },
  ],
} as unknown as Trip;

it("warns two days before when less than a third of the seats are sold", () => {
  const near = new Date("2027-01-03T14:30:00Z");
  expect(sellsFew(trip, near)).toBe(true);
  expect(sellsFew(trip, new Date("2027-01-02T14:00:00Z"))).toBe(false);
  expect(sellsFew({ ...trip, seatsBooked: 4 }, near)).toBe(false);
  expect(sellsFew({ ...trip, status: "DRAFT" }, near)).toBe(false);
});

it("reads amounts as people write them", () => {
  expect(amount("4,500")).toBe(4500);
  expect(amount(" 4500.50 ")).toBe(4500.5);
  expect([amount(""), amount("0"), amount("-5"), amount("4.500,00"), amount("free")]).toEqual([undefined, undefined, undefined, undefined, undefined]);
});

it("arrives by the estimate until the company knows better, also after midnight", () => {
  expect(timesOf(form, 480, COLOMBO)?.arrives.toISOString()).toBe("2027-01-04T22:30:00.000Z");
  expect(timesOf({ ...form, arrives: "05:00" }, 480, COLOMBO)?.arrives.toISOString()).toBe("2027-01-04T23:30:00.000Z");
  expect(timesOf(form, undefined, COLOMBO)).toBeUndefined();
});

it("sends stops in the order of travel and only the prices that are offered", () => {
  const stops = [
    { key: 1, kind: "DROPOFF" as const, place: to, time: "04:00" },
    { key: 2, kind: "PICKUP" as const, place: from, time: "20:00" },
  ];
  const input = inputOf({ ...form, mode: "SEAT_ONLY", stops }, timesOf(form, 480, COLOMBO), COLOMBO);
  expect(input?.stops.map((s) => s.kind)).toEqual(["PICKUP", "DROPOFF"]);
  expect(input).toMatchObject({ seatPrice: 4500 });
  expect(input).not.toHaveProperty("wholeVehiclePrice");
  expect(inputOf({ ...form, vanPrice: "" }, timesOf(form, 480, COLOMBO), COLOMBO)).toBeUndefined();
});

it("gives a saved draft back as it was written", () => {
  const again = formOf(trip, "2027-01-04", COLOMBO);
  expect(again).toMatchObject({ leaves: "20:00", arrives: "04:00", stops: [] });
  expect(timesOf(again, undefined, COLOMBO)?.arrives.toISOString()).toBe("2027-01-04T22:30:00.000Z");
});

it("shows what the approved screen shows for 14 seats", () => {
  expect(earnings(form, 14, 10)).toEqual({ sum: 63000, commission: 6300, rest: 56700 });
});

it("puts each trip in one list", () => {
  const before = new Date("2027-01-01T00:00:00Z");
  const after = new Date("2027-02-01T00:00:00Z");
  expect([groupOf(trip, before), groupOf(trip, after)]).toEqual(["coming", "road"]);
  expect(groupOf({ ...trip, status: "DRAFT" }, after)).toBe("coming");
  expect(kindOf({ ...trip, seatsBooked: 11 }).text).toBe("tripSoldOut");
  expect(kindOf({ ...trip, lockedMode: "PRIVATE_ONLY" }).text).toBe("tripFullVan");
});

it("keeps a trip with passengers open until somebody has finished it", () => {
  const later = new Date("2027-01-06T00:00:00Z");
  expect(groupOf(trip, later)).toBe("road");
  expect(groupOf({ ...trip, seatsBooked: 0 }, later)).toBe("finished");
  expect(groupOf({ ...trip, status: "COMPLETED" }, later)).toBe("finished");
  expect(kindOf({ ...trip, arrivesAt: "2020-01-01T00:00:00Z" }).text).toBe("tripNotFinished");
  expect(kindOf({ ...trip, status: "IN_PROGRESS" }).text).toBe("tripOnRoad");
});

it("follows the seats of the van until the company chooses others for the trip", () => {
  const seat = (label: string, closed: boolean) => ({ label, row: 1, column: Number(label), ladies: false, closed });
  const van = { layout: [seat("1", false), seat("2", false), seat("3", true)] } as unknown as VanChoice;
  expect(closedIn(planOf(form, van))).toEqual(["3"]);
  expect(closedIn(planOf({ ...form, closed: ["1"] }, van))).toEqual(["1"]);
  expect(closedIn(planOf({ ...form, closed: [] }, van))).toEqual([]);
});
