import type { components } from "@marketplace/api-client";
import type { MessageKey } from "@marketplace/localization";

export type Charge = components["schemas"]["Charge"];

/** What an extra charge of a hired van is for. */
export const chargeKinds = {
  WAITING: "extraWaitTime",
  EXTRA_STOP: "extraStop",
  ROUTE_CHANGE: "extraRoute",
  NIGHT: "extraNight",
  TOLL: "extraToll",
  PARKING: "extraParking",
  OTHER: "extraOther",
} as const satisfies Record<Charge["type"], MessageKey>;
