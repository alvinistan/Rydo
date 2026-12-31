import { passed, project } from "@marketplace/design-system";
import { expect, test } from "vitest";

const way = [project(6.93, 79.86), project(8.31, 80.41), project(9.66, 80.01)];

test("the way behind the van ends at the stop it has passed", () => {
  expect(passed(way, project(6.9, 79.9))).toBe(1);
  expect(passed(way, project(7.6, 80.1))).toBe(1);
  expect(passed(way, project(9.0, 80.2))).toBe(2);
  expect(passed(way, project(9.7, 80.0))).toBe(2);
});
