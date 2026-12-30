// Writes the ARB files that Flutter's gen-l10n reads.
import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { fileURLToPath } from "node:url";

const source = new URL("../messages/", import.meta.url);
export const target = new URL("../../mobile-core/lib/l10n/", import.meta.url);

export function toArb(language, messages) {
  const arb = { "@@locale": language };
  for (const [key, text] of Object.entries(messages)) {
    arb[key] = text;
    const names = [...text.matchAll(/\{(\w+)\}/g)].map((m) => m[1]);
    if (language === "en" && names.length > 0) {
      arb[`@${key}`] = { placeholders: Object.fromEntries(names.map((n) => [n, { type: "String" }])) };
    }
  }
  return `${JSON.stringify(arb, null, 2)}\n`;
}

/** The mobile apps also register car owners, who enter the same details as companies. */
export const readMobile = (language) => ({ ...read(language), ...read(`owner.${language}`), ...read(`car-sharing.${language}`) });

export function read(language) {
  return JSON.parse(readFileSync(new URL(`${language}.json`, source), "utf8"));
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  mkdirSync(target, { recursive: true });
  for (const language of ["en", "ta", "si"]) {
    writeFileSync(new URL(`app_${language}.arb`, target), toArb(language, readMobile(language)));
  }
}
