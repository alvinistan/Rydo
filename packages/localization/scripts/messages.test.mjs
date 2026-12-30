import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";
import { read, readMobile, target, toArb } from "./generate-arb.mjs";

const scripts = { ta: /\p{Script=Tamil}/u, si: /\p{Script=Sinhala}/u };
const placeholders = (text) => (text.match(/\{\w+\}/g) ?? []).sort();

for (const [language, script] of Object.entries(scripts)) for (const file of ["", "owner.", "admin.", "car-sharing."]) {
  test(`${file}${language} has every text, in its own script, with the same placeholders`, () => {
    const en = read(`${file}en`);
    const other = read(`${file}${language}`);
    assert.deepEqual(Object.keys(other), Object.keys(en));
    for (const [key, text] of Object.entries(other)) {
      assert.match(text, script, key);
      assert.deepEqual(placeholders(text), placeholders(en[key]), key);
    }
  });
}

test("no text is in two files", () => {
  const keys = ["en", "owner.en", "admin.en", "car-sharing.en"].flatMap((file) => Object.keys(read(file)));
  assert.deepEqual(keys.filter((key, i) => keys.indexOf(key) !== i), []);
});

test("the generated mobile files are up to date (run pnpm generate:l10n)", () => {
  for (const language of ["en", "ta", "si"]) {
    assert.equal(readFileSync(new URL(`app_${language}.arb`, target), "utf8"), toArb(language, readMobile(language)));
  }
});
