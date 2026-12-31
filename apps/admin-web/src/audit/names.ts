import type { MessageKey } from "@marketplace/localization";

/** What an entry is about. The parts of the vehicle catalogue share one name. */
const types: Record<string, MessageKey> = {
  USER: "auditTypeUser",
  OWNER: "auditTypeOwner",
  DRIVER: "auditTypeDriver",
  VEHICLE: "auditTypeVehicle",
  BANK_ACCOUNT: "auditTypeBankAccount",
  TRIP: "auditTypeTrip",
  BOOKING: "auditTypeBooking",
  SCHEDULED_SERVICE: "auditTypeScheduledService",
  PRIVATE_HIRE: "auditTypePrivateHire",
  CHARGE: "auditTypeCharge",
  PAYMENT: "auditTypePayment",
  REFUND: "auditTypeRefund",
  SETTLEMENT: "auditTypeSettlement",
  PAYOUT: "auditTypePayout",
  PAYOUT_FILE: "auditTypePayoutFile",
  GATEWAY_DEPOSIT: "auditTypeGatewayDeposit",
  BUSINESS_RULE: "auditTypeBusinessRule",
  LOCATION: "auditTypeLocation",
  ROUTE: "auditTypeRoute",
  MODEL_REQUEST: "auditTypeModelRequest",
  CAR_OWNER: "auditTypeCarOwner",
  SHARED_CAR: "auditTypeSharedCar",
  CAR_TRIP: "auditTypeCarTrip",
  CAR_TRIP_PLAN: "auditTypeCarTripPlan",
  CAR_BOOKING: "auditTypeCarBooking",
  CAR_SHARING: "auditTypeCarSharing",
  CS_APPROVAL: "auditTypeCsApproval",
  EMERGENCY_CONTACT: "auditTypeEmergencyContact",
  HELP: "auditTypeHelp",
  AUDIT_LOG: "auditTypeAuditLog",
  VEHICLE_BRAND: "auditTypeCatalogue",
  VEHICLE_MODEL: "auditTypeCatalogue",
  VEHICLE_VARIANT: "auditTypeCatalogue",
  VEHICLE_CATEGORY: "auditTypeCatalogue",
  VEHICLE_FEATURE: "auditTypeCatalogue",
};

const actions: Record<string, MessageKey> = {
  CREATE: "auditDidCreate",
  ADDED: "auditDidCreate",
  DEPOSIT_RECORDED: "auditDidCreate",
  PAYOUT_FILE_CREATED: "auditDidCreate",
  UPDATE: "auditDidUpdate",
  CHANGE: "auditDidUpdate",
  REMOVE: "auditDidRemove",
  RETIRE: "auditDidRetire",
  VIEW: "auditDidView",
  REGISTER: "auditDidRegister",
  SUBMIT: "auditDidSubmit",
  APPROVE: "auditDidApprove",
  REFUND_APPROVED: "auditDidApprove",
  PAYOUT_APPROVED: "auditDidApprove",
  MORE_INFO: "auditDidMoreInfo",
  REJECT: "auditDidReject",
  REFUSED: "auditDidReject",
  SUSPEND: "auditDidSuspend",
  RESTORE: "auditDidRestore",
  INVITE: "auditDidInvite",
  JOIN: "auditDidJoin",
  ADD_LEAVE: "auditDidAddLeave",
  REMOVE_LEAVE: "auditDidRemoveLeave",
  ASSIGN_DRIVER: "auditDidAssignDriver",
  END_DRIVER: "auditDidEndDriver",
  REPLACE_DRIVER: "auditDidReplaceDriver",
  CHANGE_LAYOUT: "auditDidChangeLayout",
  SEATS: "auditDidChangeLayout",
  PUBLISH: "auditDidPublish",
  UNPUBLISH: "auditDidUnpublish",
  WITHDRAW: "auditDidUnpublish",
  PLAN_CHANGED: "auditDidPlanChanged",
  CANCEL: "auditDidCancel",
  START: "auditDidStart",
  COMPLETE: "auditDidComplete",
  PAUSE: "auditDidPause",
  RESUME: "auditDidResume",
  TRIP_PASSENGERS_MOVED: "auditDidMoved",
  PRICE: "auditDidPrice",
  OPEN: "auditDidOpen",
  CLOSE: "auditDidClose",
  COMPLAINT_REFUND: "auditDidComplaint",
  END: "auditDidEnd",
  SEE_PLACE: "auditDidSeePlace",
  DIFFERENCE_DECIDED: "auditDidDifferenceDecided",
  PAYOUT_PAID: "auditDidPaid",
  PAYOUT_RETURNED: "auditDidPayoutReturned",
  PAYOUT_SENT_AGAIN: "auditDidSentAgain",
  REFUND_CONFIRMED: "auditDidConfirmed",
  DOWNLOAD: "auditDidDownload",
  PAYOUT_FILE_OPENED: "auditDidDownload",
  STAFF_LOGIN: "auditDidStaffLogin",
  STAFF_LOGIN_FAILED: "auditDidLoginFailed",
  SESSION_TOKEN_REUSED: "auditDidTokenReused",
  FIRST_ADMIN_CREATED: "auditDidAdminSet",
  ADMIN_RECOVERED: "auditDidAdminSet",
  STATUS: "auditDidStatus",
};

/** A new kind of entry is readable before it has its words. */
const plain = (code: string) => code.charAt(0) + code.slice(1).toLowerCase().replaceAll("_", " ");

export const typeName = (t: (key: MessageKey) => string, code: string) => (types[code] ? t(types[code]) : plain(code));
export const actionName = (t: (key: MessageKey) => string, code: string) => (actions[code] ? t(actions[code]) : plain(code));

/** One line for each value that is not the same before and after. */
export function changes(before: Record<string, unknown> = {}, after: Record<string, unknown> = {}) {
  const text = (value: unknown) => (value === undefined || value === null || value === "" ? "" : typeof value === "object" ? JSON.stringify(value) : String(value));
  return [...new Set([...Object.keys(before), ...Object.keys(after)])]
    .filter((key) => key !== "reason" && text(before[key]) !== text(after[key]))
    .map((key) => ({ key, before: text(before[key]), after: text(after[key]) }));
}
