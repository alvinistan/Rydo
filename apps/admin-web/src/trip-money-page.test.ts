import { expect, test } from "vitest";
import { shared } from "./trip-money-page";

const company = { company: "", customers: 0, commission: 0, moved: 0, state: "WAITS" } as const;

test("companies and platform together get what the passengers paid", () => {
  const nila = { ...company, cash: 0, toBank: 0 };
  const jana = { ...company, cash: 4000, toBank: 36400 };
  expect(shared({ companies: [nila, jana], commission: 4560, differences: 640, held: 0 })).toBe(45600);
});

test("cents do not get lost", () => {
  expect(shared({ companies: [{ ...company, cash: 0, toBank: 0.1 }], commission: 0.2, differences: 0, held: 0 })).toBe(0.3);
});
