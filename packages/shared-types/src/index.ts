/** Languages every app supports, in the order they are offered. */
export const LANGUAGES = ["en", "ta", "si"] as const;
export type Language = (typeof LANGUAGES)[number];

export function isLanguage(value: unknown): value is Language {
  return LANGUAGES.includes(value as Language);
}

/** Turns the ways people write a Sri Lankan mobile number, such as 077 123 4567, into +94771234567. */
export function parseMobileNumber(text: string): string | undefined {
  const match = /^(?:\+94|0094|94|0)?(7\d{8})$/.exec(text.replace(/[\s()-]/g, ""));
  return match ? `+94${match[1]}` : undefined;
}

/** The state of a check in which the person can still change details and papers, and send them. */
export const isOpen = (status: string) => ["DRAFT", "MORE_INFO", "REJECTED"].includes(status);

export { clockTime, momentAt, nextTime } from "./moments";

/** An amount as people write it, such as "4,500" or "4500.50". */
export function amount(text: string): number | undefined {
  const plain = text.replace(/[,\s]/g, "");
  return /^\d{1,8}(\.\d{1,2})?$/.test(plain) && Number(plain) >= 1 ? Number(plain) : undefined;
}
