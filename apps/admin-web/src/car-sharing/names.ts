import type { MessageKey } from "@marketplace/localization";
import type { Approval } from "./api";

export const methods = {
  COST_SHARING: "pricingCostSharing",
  FIXED_PRICE: "pricingFixedPrice",
} as const satisfies Record<Approval["pricingMethod"], MessageKey>;

export const kinds = {
  LEGAL: "approvalLegal",
  INSURANCE: "approvalInsurance",
} as const satisfies Record<Approval["kind"], MessageKey>;

export const states = {
  PLANNED: "approvalPlanned",
  VALID: "approvalValid",
  EXPIRED: "approvalExpired",
  ENDED: "approvalEnded",
} as const satisfies Record<Approval["state"], MessageKey>;

export const methodList = Object.keys(methods) as Approval["pricingMethod"][];
export const kindList = Object.keys(kinds) as Approval["kind"][];
