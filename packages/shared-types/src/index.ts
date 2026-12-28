/** Languages every app supports, in the order they are offered. */
export const LANGUAGES = ["en", "ta", "si"] as const;
export type Language = (typeof LANGUAGES)[number];

export function isLanguage(value: unknown): value is Language {
  return LANGUAGES.includes(value as Language);
}
