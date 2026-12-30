import { ApiError } from "@marketplace/api-client";
import type { MessageKey } from "@marketplace/localization";

const texts: Record<string, MessageKey> = {
  CODE_WRONG: "errorCode",
  TOO_MANY_ATTEMPTS: "errorTooMany",
  SMS_NOT_AVAILABLE: "errorSms",
  ACCOUNT_SUSPENDED: "errorSuspended",
  FILE_TYPE_REFUSED: "errorFileType",
  CONTENT_TOO_LARGE: "errorFileLarge",
  PAYLOAD_TOO_LARGE: "errorFileLarge",
  DOCUMENT_EXPIRED: "errorEndDate",
  EXPIRY_NEEDED: "errorEndDate",
  DOCUMENTS_MISSING: "errorPapersMissing",
  COMPANY_SUSPENDED: "errorCompanySuspended",
};

/** The text for a failed request. `own` adds or replaces texts for one page. */
export function errorText(error: unknown, own: Record<string, MessageKey> = {}): MessageKey {
  if (!(error instanceof ApiError)) return "errorConnection";
  return own[error.code] ?? texts[error.code] ?? "errorBody";
}
