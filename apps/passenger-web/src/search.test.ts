import { describe, expect, it } from "vitest";
import type { Offer } from "./api";
import { fits, noFilters, pick, readSearch, writeSearch } from "./search";

const offer = { airConditioned: true, categoryId: "large", product: "RETURN_TRIP", features: ["usb"], roofType: "High roof" } as unknown as Offer;

describe("search", () => {
  it("survives the way through the address", () => {
    const search = { from: "a", to: "b", date: "2027-01-04", people: 3 };
    expect(readSearch(new URLSearchParams(writeSearch(search)), "2026-12-30")).toEqual(search);
  });

  it("repairs a wrong address", () => {
    expect(readSearch(new URLSearchParams("date=2020-01-01&people=99"), "2026-12-30")).toEqual({ from: "", to: "", date: "2026-12-30", people: 1 });
    expect(readSearch(new URLSearchParams("date=x&people=1.5"), "2026-12-30").people).toBe(1);
  });

  it("filters: any of a group, all comforts", () => {
    expect(fits(offer, noFilters)).toBe(true);
    expect(fits(offer, { ...noFilters, ac: [false] })).toBe(false);
    expect(fits(offer, { ...noFilters, ac: [true, false], categories: ["small", "large"] })).toBe(true);
    expect(fits(offer, { ...noFilters, features: ["usb", "wifi"] })).toBe(false);
    expect(fits(offer, { ...noFilters, highRoof: true, products: ["RETURN_TRIP"] })).toBe(true);
    expect(fits(offer, { ...noFilters, products: ["SCHEDULED"] })).toBe(false);
  });

  it("never chooses more seats than people", () => {
    expect(pick([], 3, 2)).toEqual([3]);
    expect(pick([3, 4], 5, 2)).toEqual([4, 5]);
    expect(pick([3, 4], 3, 2)).toEqual([4]);
  });
});
