import type { Catalogue, Model, Variant } from "./api";

/** "Wagon R", "wagonr" and "WAGON-R" are the same to a person who searches. */
const plain = (text: string) => text.toLowerCase().replace(/[^\p{L}\p{N}\p{M}|]/gu, "");

/** Models with the variants that match. Every word must appear in the brand, model, other name, code or variant. */
export function filterModels(catalogue: Catalogue, search: string, brandId: string): { model: Model; variants: Variant[] }[] {
  const words = search.split(/\s+/).map(plain).filter(Boolean);
  const matches = (parts: string[]) => {
    const text = plain(parts.join("|"));
    return words.every((word) => text.includes(word));
  };
  return catalogue.models
    .filter((model) => !brandId || model.brandId === brandId)
    .map((model) => {
      const names = [model.brandName, model.name, ...model.aliases];
      const own = catalogue.variants.filter((variant) => variant.modelId === model.id);
      return { model, variants: own.filter((v) => matches([...names, v.modelCode ?? "", v.name])), found: matches(names) };
    })
    .filter(({ variants, found }) => found || variants.length > 0);
}
