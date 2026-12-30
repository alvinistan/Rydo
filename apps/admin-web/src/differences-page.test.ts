import type { components } from "@marketplace/api-client";
import { expect, it } from "vitest";
import { goesTo } from "./differences-page";

type Difference = components["schemas"]["PriceDifference"];
const one = (state: Difference["state"], platformGets?: number, firstCompanyGets?: number) => ({ state, platformGets, firstCompanyGets }) as Difference;

it("says who gets the difference", () => {
  expect(goesTo(one("GIVEN_OUT", 320, 0))[0]).toBe("diffPlatform");
  expect(goesTo(one("GIVEN_OUT", 0, 320))[0]).toBe("diffFirst");
  expect(goesTo(one("GIVEN_OUT", 160, 160))[0]).toBe("diffShared");
  expect(goesTo(one("TRIP_NOT_FINISHED"))[0]).toBe("diffWaits");
  expect(goesTo(one("DECISION_NEEDED"))[0]).toBe("diffDecide");
  expect(goesTo(one("NOTHING_LEFT"))[0]).toBe("diffNothing");
});
