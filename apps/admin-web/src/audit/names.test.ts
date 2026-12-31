import { expect, test } from "vitest";
import { actionName, changes, typeName } from "./names";

test("only what changed is listed, without the reason that has its own column", () => {
  expect(changes({ status: "VERIFIED", seats: 14, note: "" }, { status: "SUSPENDED", seats: 14, reason: "False papers", days: [1, 2] })).toEqual([
    { key: "status", before: "VERIFIED", after: "SUSPENDED" },
    { key: "days", before: "", after: "[1,2]" },
  ]);
  expect(changes()).toEqual([]);
});

test("a kind of entry without its own words stays readable", () => {
  const t = (key: string) => key;
  expect(actionName(t, "PAYOUT_PAID")).toBe("auditDidPaid");
  expect(typeName(t, "VEHICLE_BRAND")).toBe("auditTypeCatalogue");
  expect(actionName(t, "SOMETHING_NEW")).toBe("Something new");
});
