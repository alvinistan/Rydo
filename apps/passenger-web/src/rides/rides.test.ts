import { expect, it } from "vitest";
import { answerTime, earnings, emptyRide, formOfPlan, groupRides, initials, journeyOf, nextRide, type Plan, type Ride, type RideForm, timesOf, whole } from "./rides";

const zone = "Asia/Colombo";
const colombo = { id: "c", nameEn: "Colombo" };
const jaffna = { id: "j", nameEn: "Jaffna" };
const form: RideForm = { ...emptyRide, from: colombo, to: jaffna, day: "2027-01-09", leaves: "22:00", vehicleId: "v", seats: "3", price: "4,500" };

it("counts stops from the departure, also after midnight", () => {
  const vavuniya = { key: 1, place: { id: "x", nameEn: "Vavuniya" }, time: "02:30", pickup: true, dropoff: true };
  const kurunegala = { ...vavuniya, key: 2, place: { id: "k", nameEn: "Kurunegala" }, time: "23:45" };
  const own = { ...form, arrives: "05:30", stops: [vavuniya, kurunegala] };
  const journey = journeyOf(own, timesOf(own, undefined, zone), 3, zone);
  expect(journey).toMatchObject({ minutes: 450, seats: 3, seatPrice: 4500, bags: 1, bagKg: 20 });
  expect(journey?.stops.map((stop) => [stop.placeId, stop.minutes])).toEqual([["k", 105], ["x", 270]]);
});

it("uses the road until the owner enters an arrival, and refuses what is not possible", () => {
  const times = timesOf(form, 450, zone);
  expect(times?.arrives.toISOString()).toBe("2027-01-10T00:00:00.000Z");
  expect(timesOf(form, undefined, zone)).toBeUndefined();
  expect(journeyOf(form, times, 2, zone)).toBeUndefined();
  expect(journeyOf({ ...form, to: colombo }, times, 3, zone)).toBeUndefined();
  expect(journeyOf({ ...form, bagKg: "x" }, times, 3, zone)).toBeUndefined();
  expect(journeyOf({ ...form, stops: [{ key: 1, place: jaffna, time: "23:00", pickup: false, dropoff: false }] }, times, 3, zone)).toBeUndefined();
});

it("reads a weekly trip back into the same journey", () => {
  const journey = { fromId: "c", toId: "j", minutes: 450, stops: [{ placeId: "x", pickup: true, dropoff: false, minutes: 270 }], vehicleId: "v", seats: 2, seatPrice: 4500, negotiable: false, detourKm: 0, bags: 0, wishes: ["QUIET" as const] };
  const plan: Plan = { id: "p", active: true, journey, places: [colombo, jaffna, { id: "x", nameEn: "Vavuniya" }], vehicle: "", weekdays: [6], leaves: "20:00", startsOn: "2027-01-09", days: [] };
  const read = formOfPlan(plan, zone);
  expect(journeyOf(read, timesOf(read, undefined, zone), 3, zone)).toEqual(journey);
});

it("keeps days of weekly trips out of the coming trips", () => {
  const now = new Date("2027-01-05T00:00:00Z");
  const ride = (id: string, change: Partial<Ride>) => ({ id, status: "PUBLISHED", arrivesAt: "2027-01-09T10:00:00Z", ...change }) as Ride;
  const { coming, finished } = groupRides(
    [ride("old", { arrivesAt: "2027-01-01T10:00:00Z", planId: "p" }), ride("draft", { status: "DRAFT", arrivesAt: "2027-01-01T10:00:00Z" }), ride("week", { planId: "p" }), ride("no", { status: "CANCELLED" }), ride("next", {})],
    now,
  );
  expect(coming.map((one) => one.id)).toEqual(["draft", "next"]);
  expect(finished.map((one) => one.id)).toEqual(["old"]);
});

it("shows a trip until its owner has finished it", () => {
  const now = new Date("2027-01-05T06:30:00Z");
  const ride = (id: string, change: Partial<Ride>) =>
    ({ id, status: "PUBLISHED", bookedSeats: 1, planId: "p", startsFrom: "2027-01-05T06:00:00Z", arrivesAt: "2027-01-05T06:20:00Z", ...change }) as Ride;
  const { coming, finished } = groupRides(
    [ride("due", {}), ride("empty", { bookedSeats: 0 }), ride("road", { status: "IN_PROGRESS" }), ride("done", { status: "COMPLETED" }), ride("later", { startsFrom: "2027-01-05T07:00:00Z", arrivesAt: "2027-01-05T09:00:00Z" })],
    now,
  );
  expect(coming.map((one) => one.id)).toEqual(["due", "road"]);
  expect(finished.map((one) => one.id)).toEqual(["done", "empty"]);
});

it("takes the commission from the whole sum and only reads whole numbers", () => {
  expect(earnings(4500, 3, 10)).toEqual({ sum: 13500, commission: 1350, rest: 12150 });
  expect([whole("3", 1, 3), whole("4", 1, 3), whole("", 0, 3), whole("1.5", 0, 3)]).toEqual([3, undefined, undefined, undefined]);
});

it("rounds long answer times to hours", () => {
  expect([answerTime(0), answerTime(89), answerTime(90), answerTime(260)].map(({ unit, count }) => `${unit} ${count}`)).toEqual(["profileMinutes 1", "profileMinutes 89", "profileHours 2", "profileHours 4"]);
});

it("makes initials for an owner without a photo", () => {
  expect(["K. Aravinthan", "Priya", "க. யாழினி", ""].map(initials)).toEqual(["KA", "P", "கயா", ""]);
});

it("finds the next trip, also a day of a weekly one", () => {
  const now = new Date("2027-01-05T06:30:00Z");
  const ride = (id: string, status: string, departsAt: string) => ({ id, status, departsAt, startsFrom: departsAt, bookedSeats: 0, planId: "p" }) as Ride;
  const missed = ride("missed", "PUBLISHED", "2027-01-05T06:00:00Z");
  const next = ride("next", "PUBLISHED", "2027-01-06T06:00:00Z");
  expect(nextRide([ride("draft", "DRAFT", "2027-01-06T05:00:00Z"), missed, next], now)?.id).toBe("next");
  expect(nextRide([ride("road", "IN_PROGRESS", "2027-01-05T01:00:00Z"), next], now)?.id).toBe("road");
  expect(nextRide([missed], now)).toBeUndefined();
});
