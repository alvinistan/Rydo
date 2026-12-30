import { type Messages, messages } from "@marketplace/localization";
import { isLanguage, type Language } from "@marketplace/shared-types";
import i18next from "i18next";
import { initReactI18next } from "react-i18next";

declare module "i18next" {
  interface CustomTypeOptions {
    resources: { translation: Messages };
  }
}

const STORAGE_KEY = "language";

/** The saved choice, then the browser's languages, then English. */
export function initialLanguage(saved: string | null, preferred: readonly string[]): Language {
  if (isLanguage(saved)) return saved;
  return preferred.map((tag) => tag.split("-")[0]).find(isLanguage) ?? "en";
}

function readSaved(): string | null {
  try {
    return localStorage.getItem(STORAGE_KEY);
  } catch {
    return null; // Storage can be blocked by the browser's privacy settings.
  }
}

export const i18n = i18next.createInstance();

export async function startI18n() {
  i18n.on("languageChanged", (language) => {
    document.documentElement.lang = language;
  });
  await i18n.use(initReactI18next).init({
    lng: initialLanguage(readSaved(), navigator.languages),
    fallbackLng: "en",
    resources: Object.fromEntries(Object.entries(messages).map(([language, translation]) => [language, { translation }])),
    interpolation: { prefix: "{", suffix: "}", escapeValue: false },
  });
}

export async function changeLanguage(language: Language) {
  await i18n.changeLanguage(language);
  try {
    localStorage.setItem(STORAGE_KEY, language);
  } catch {
    // The choice then lasts until the page is closed.
  }
}
