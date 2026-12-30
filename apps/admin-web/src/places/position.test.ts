import { expect, test } from "vitest";
import { parsePosition } from "./position";

test("reads a position as maps copy it", () => {
  expect(parsePosition("9.6684, 80.0074")).toEqual({ latitude: 9.6684, longitude: 80.0074 });
  expect(parsePosition(" (6.93 79.85) ")).toEqual({ latitude: 6.93, longitude: 79.85 });
});

test.each(["", "Jaffna", "9.6684", "80.0074, 9.6684", "51.5, 0.12", "9.6,80.0,1"])("refuses %j", (text) => {
  expect(parsePosition(text)).toBeNull();
});
