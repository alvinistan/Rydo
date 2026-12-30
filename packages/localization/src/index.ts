import type { Language } from "@marketplace/shared-types";
import adminEn from "../messages/admin.en.json";
import adminSi from "../messages/admin.si.json";
import adminTa from "../messages/admin.ta.json";
import en from "../messages/en.json";
import ownerEn from "../messages/owner.en.json";
import ownerSi from "../messages/owner.si.json";
import ownerTa from "../messages/owner.ta.json";
import si from "../messages/si.json";
import ta from "../messages/ta.json";

export type MessageKey = keyof typeof en | keyof typeof adminEn | keyof typeof ownerEn;
export type Messages = Record<MessageKey, string>;

export const messages: Record<Language, Messages> = {
  en: { ...en, ...ownerEn, ...adminEn },
  ta: { ...ta, ...ownerTa, ...adminTa },
  si: { ...si, ...ownerSi, ...adminSi },
};

/** Each language in its own script, for the language picker. */
export const languageNames: Record<Language, string> = { en: "English", ta: "தமிழ்", si: "සිංහල" };
