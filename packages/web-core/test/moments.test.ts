import { expect, it } from "vitest";
import { clockTime, momentAt, nextTime } from "@marketplace/shared-types";

const COLOMBO = "Asia/Colombo";

it("reads days and times as in Sri Lanka, wherever the computer is", () => {
  expect(momentAt("2026-12-30", "14:00", COLOMBO).toISOString()).toBe("2026-12-30T08:30:00.000Z");
  expect(momentAt("2026-12-30", "02:00", COLOMBO).toISOString()).toBe("2026-12-29T20:30:00.000Z");
  expect(clockTime(new Date("2026-12-29T20:30:00Z"), COLOMBO)).toBe("02:00");
  expect(clockTime(new Date("2026-12-29T18:30:00Z"), COLOMBO)).toBe("00:00");
});

it("puts a stop after midnight on the next day", () => {
  const leaves = momentAt("2026-12-31", "23:00", COLOMBO);
  expect(nextTime(leaves, "23:00", COLOMBO)).toEqual(leaves);
  expect(nextTime(leaves, "23:30", COLOMBO)).toEqual(momentAt("2026-12-31", "23:30", COLOMBO));
  expect(nextTime(leaves, "05:00", COLOMBO)).toEqual(momentAt("2027-01-01", "05:00", COLOMBO));
});
