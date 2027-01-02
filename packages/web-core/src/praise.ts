import type { components } from "@marketplace/api-client";
import type { MessageKey } from "@marketplace/localization";

/** What a passenger can praise in a review. */
export const praiseNames = {
  ON_TIME: "vanRateOnTime",
  CLEAN_VAN: "vanRateCleanVan",
  SAFE_DRIVING: "vanRateSafeDriving",
  HELPFUL_DRIVER: "vanRateHelpfulDriver",
} as const satisfies Record<components["schemas"]["ReviewPraise"], MessageKey>;
