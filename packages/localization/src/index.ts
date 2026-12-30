import type { Language } from "@marketplace/shared-types";
import en from "../messages/en.json";
import si from "../messages/si.json";
import ta from "../messages/ta.json";

export type MessageKey = keyof typeof en;
export type Messages = Record<MessageKey, string>;

export const messages: Record<Language, Messages> = { en, ta, si };

/** Each language in its own script, for the language picker. */
export const languageNames: Record<Language, string> = { en: "English", ta: "தமிழ்", si: "සිංහල" };
