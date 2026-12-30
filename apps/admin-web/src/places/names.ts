import type { MessageKey } from "@marketplace/localization";
import type { Place } from "./api";

export const kinds = {
  TOWN: "placeTown",
  AIRPORT: "placeAirport",
  BUS_STAND: "placeBusStand",
  LANDMARK: "placeLandmark",
  STOP: "placeStop",
} as const satisfies Record<Place["type"], MessageKey>;

/** Nobody has confirmed these positions yet. A stop at its town is only as exact as the town. */
export const toCheck = (place: Place) => place.positionSource === "ESTIMATE";

export const placeErrors = {
  PLACE_EXISTS: "errorPlaceExists",
  PLACE_AREA_WRONG: "errorPlaceArea",
  PLACE_UNKNOWN: "errorPlaceUnknown",
  SAME_PLACE: "errorSamePlace",
} as const satisfies Record<string, MessageKey>;
