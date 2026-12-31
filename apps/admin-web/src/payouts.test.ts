import type { components } from "@marketplace/api-client";
import { expect, it } from "vitest";
import { cents } from "./deposits-page";
import { isOpen } from "./payouts-page";

it("reads amounts in whole cents", () => {
  expect(cents("48,000.10")).toBe(4_800_010);
  expect(cents("0.29")).toBe(29);
  expect(cents("0")).toBe(0);
  for (const wrong of ["", "-5", "1.234", "abc"]) expect(cents(wrong), wrong).toBeUndefined();
});

it("asks the admin only about payouts that need somebody", () => {
  const open = (state: components["schemas"]["Payout"]["state"]) => isOpen({ payout: { state } } as components["schemas"]["AdminPayout"]);
  expect((["TO_APPROVE", "NO_ACCOUNT", "SENT", "RETURNED", "ON_HOLD"] as const).every(open)).toBe(true);
  expect((["READY", "PAID", "NEXT_TIME"] as const).some(open)).toBe(false);
});
