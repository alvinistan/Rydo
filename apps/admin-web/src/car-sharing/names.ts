import type { MessageKey } from "@marketplace/localization";
import type { Approval } from "./api";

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

export const kindList = Object.keys(kinds) as Approval["kind"][];
