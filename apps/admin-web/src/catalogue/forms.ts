import type { MessageKey } from "@marketplace/localization";
import { z } from "zod";
import type { Brand, Catalogue, Category, Change, Feature, Model, Variant } from "./api";

/** The entry that a dialog is open for. Without `entry`, a new one is added. */
export type Editing =
  | { kind: "brand"; entry?: Brand }
  | { kind: "model"; entry?: Model }
  | { kind: "variant"; entry?: Variant }
  | { kind: "category"; entry?: Category }
  | { kind: "feature"; entry?: Feature };

/** Inputs hold text. The change that is sent is made from it after the checks. */
export type Values = Record<string, string | boolean>;

export interface Field {
  name: string;
  label: MessageKey;
  hint?: MessageKey;
  type: "text" | "number" | "checkbox" | "select" | "area";
  options?: { value: string; label?: MessageKey; text?: string }[];
  /** Vehicles rely on the value, so it stays as it was created. */
  fixed?: boolean;
}

export interface FormSpec {
  title: MessageKey;
  fields: Field[];
  values: Values;
  schema: z.ZodType<Values, Values>;
  toChange: (values: Values) => Change;
}

export const seatStatuses = {
  UNKNOWN: "seatsUnknown",
  REQUIRES_VERIFICATION: "seatsToCheck",
  REFERENCE_ONLY: "fieldReferenceSeats",
} as const satisfies Record<Variant["capacityStatus"], MessageKey>;

export const groups = {
  CLIMATE: "groupClimate",
  COMFORT: "groupComfort",
  SAFETY: "groupSafety",
  DRIVING: "groupDriving",
  CONNECTIVITY: "groupConnectivity",
  PASSENGER: "groupPassenger",
} as const satisfies Record<Feature["group"], MessageKey>;

export const valueTypes = {
  BOOLEAN: "valueBoolean",
  NUMBER: "valueNumber",
  TEXT: "valueText",
} as const satisfies Record<Feature["valueType"], MessageKey>;

const message = (key: MessageKey) => key;
const required = z.string().trim().min(1, message("errorRequired")).max(60);
const optional = z.string().trim().max(60);
const seats = z.string().regex(/^[1-9]\d?$/, message("errorWholeNumber"));
const code = z.string().regex(/^[A-Z][A-Z0-9_]{1,39}$/, message("errorCodeFormat"));

const translate = (options: Record<string, MessageKey>) => Object.entries(options).map(([value, label]) => ({ value, label }));
const text = (values: Values, name: string) => String(values[name] ?? "").trim();
const orNothing = (values: Values, name: string) => text(values, name) || undefined;
const isOn = (values: Values, name: string) => values[name] === true;

const name: Field = { name: "name", label: "fieldName", type: "text" };
const translatedNames: Field[] = [
  { name: "nameTa", label: "fieldNameTa", type: "text" },
  { name: "nameSi", label: "fieldNameSi", type: "text" },
];
const active: Field = { name: "active", label: "fieldActive", hint: "fieldActiveHint", type: "checkbox" };
const shortCode: Field = { name: "code", label: "fieldCode", hint: "fieldCodeHint", type: "text", fixed: true };

export function formFor(editing: Editing, catalogue: Catalogue): FormSpec {
  switch (editing.kind) {
    case "brand": {
      const { entry } = editing;
      return {
        title: entry ? "catalogueEditBrand" : "catalogueAddBrand",
        fields: [name, active],
        values: { name: entry?.name ?? "", active: entry?.active ?? true },
        schema: z.object({ name: required, active: z.boolean() }),
        toChange: (v) => ({ kind: "brand", id: entry?.id, body: { name: text(v, "name"), active: isOn(v, "active") } }),
      };
    }
    case "model": {
      const { entry } = editing;
      return {
        title: entry ? "catalogueEditModel" : "catalogueAddModel",
        fields: [
          {
            name: "brandId",
            label: "catalogueBrand",
            type: "select",
            fixed: true,
            options: catalogue.brands.map((b) => ({ value: b.id, text: b.name })),
          },
          name,
          { name: "aliases", label: "fieldAliases", hint: "fieldAliasesHint", type: "text" },
          active,
        ],
        values: {
          brandId: entry?.brandId ?? "",
          name: entry?.name ?? "",
          aliases: entry?.aliases.join(", ") ?? "",
          active: entry?.active ?? true,
        },
        schema: z.object({ brandId: required, name: required, aliases: z.string(), active: z.boolean() }),
        toChange: (v) => ({
          kind: "model",
          id: entry?.id,
          body: {
            brandId: text(v, "brandId"),
            name: text(v, "name"),
            aliases: text(v, "aliases").split(",").map((alias) => alias.trim()).filter(Boolean),
            active: isOn(v, "active"),
          },
        }),
      };
    }
    case "variant": {
      const { entry } = editing;
      return {
        title: entry ? "catalogueEditVariant" : "catalogueAddVariant",
        fields: [
          {
            name: "modelId",
            label: "fieldModel",
            type: "select",
            fixed: true,
            options: catalogue.models.map((m) => ({ value: m.id, text: `${m.brandName} ${m.name}` })),
          },
          { name: "modelCode", label: "modelCode", type: "text" },
          { ...name, label: "variantName" },
          { name: "bodyType", label: "fieldBodyType", type: "text" },
          { name: "roofType", label: "fieldRoofType", type: "text" },
          {
            name: "suggestedCategoryId",
            label: "fieldSuggestedCategory",
            type: "select",
            options: catalogue.categories.map((c) => ({ value: c.id, text: c.name })),
          },
          { name: "capacityStatus", label: "fieldSeatStatus", type: "select", options: translate(seatStatuses) },
          { name: "referencePassengerSeats", label: "fieldReferenceSeats", type: "number" },
          { name: "codeVerified", label: "fieldCodeVerified", type: "checkbox" },
          { name: "sourceNote", label: "fieldSourceNote", hint: "fieldSourceHint", type: "area" },
          active,
        ],
        values: {
          modelId: entry?.modelId ?? "",
          modelCode: entry?.modelCode ?? "",
          name: entry?.name ?? "",
          bodyType: entry?.bodyType ?? "",
          roofType: entry?.roofType ?? "",
          suggestedCategoryId: entry?.suggestedCategoryId ?? "",
          capacityStatus: entry?.capacityStatus ?? "UNKNOWN",
          referencePassengerSeats: entry?.referencePassengerSeats?.toString() ?? "",
          codeVerified: entry?.codeVerified ?? false,
          sourceNote: entry?.sourceNote ?? "",
          active: entry?.active ?? true,
        },
        schema: z
          .object({
            modelId: required,
            modelCode: z.string().trim().max(30),
            name: required,
            bodyType: optional,
            roofType: optional,
            suggestedCategoryId: z.string(),
            capacityStatus: z.string(),
            referencePassengerSeats: z.string(),
            codeVerified: z.boolean(),
            sourceNote: z.string().trim().max(500),
            active: z.boolean(),
          })
          .superRefine((v, context) => {
            const problem = (path: string, key: MessageKey) => context.addIssue({ code: "custom", path: [path], message: key });
            const hasSeats = v.capacityStatus === "REFERENCE_ONLY";
            if (hasSeats && !seats.safeParse(v.referencePassengerSeats).success) problem("referencePassengerSeats", "errorWholeNumber");
            if (v.codeVerified && !v.modelCode) problem("modelCode", "errorModelCodeRequired");
            if ((hasSeats || v.codeVerified) && !v.sourceNote) problem("sourceNote", "errorSourceRequired");
          }),
        toChange: (v) => {
          const capacityStatus = text(v, "capacityStatus") as Variant["capacityStatus"];
          return {
            kind: "variant",
            id: entry?.id,
            body: {
              modelId: text(v, "modelId"),
              modelCode: orNothing(v, "modelCode"),
              name: text(v, "name"),
              bodyType: orNothing(v, "bodyType"),
              roofType: orNothing(v, "roofType"),
              suggestedCategoryId: orNothing(v, "suggestedCategoryId"),
              capacityStatus,
              referencePassengerSeats: capacityStatus === "REFERENCE_ONLY" ? Number(v.referencePassengerSeats) : undefined,
              codeVerified: isOn(v, "codeVerified"),
              sourceNote: orNothing(v, "sourceNote"),
              active: isOn(v, "active"),
            },
          };
        },
      };
    }
    case "category": {
      const { entry } = editing;
      return {
        title: entry ? "catalogueEditCategory" : "catalogueAddCategory",
        fields: [
          shortCode,
          name,
          ...translatedNames,
          { name: "minPassengerSeats", label: "fieldMinSeats", type: "number" },
          { name: "maxPassengerSeats", label: "fieldMaxSeats", type: "number" },
          { name: "sortOrder", label: "fieldOrder", type: "number" },
          active,
        ],
        values: {
          code: entry?.code ?? "",
          name: entry?.name ?? "",
          nameTa: entry?.nameTa ?? "",
          nameSi: entry?.nameSi ?? "",
          minPassengerSeats: entry?.minPassengerSeats.toString() ?? "",
          maxPassengerSeats: entry?.maxPassengerSeats.toString() ?? "",
          sortOrder: (entry?.sortOrder ?? Math.max(0, ...catalogue.categories.map((c) => c.sortOrder)) + 1).toString(),
          active: entry?.active ?? true,
        },
        schema: z
          .object({
            code,
            name: required,
            nameTa: optional,
            nameSi: optional,
            minPassengerSeats: seats,
            maxPassengerSeats: seats,
            sortOrder: z.string().regex(/^[1-9]\d{0,2}$/, message("errorWholeNumber")),
            active: z.boolean(),
          })
          .refine((v) => Number(v.maxPassengerSeats) >= Number(v.minPassengerSeats), {
            path: ["maxPassengerSeats"],
            message: message("errorSeatRange"),
          }),
        toChange: (v) => ({
          kind: "category",
          id: entry?.id,
          body: {
            code: text(v, "code"),
            name: text(v, "name"),
            nameTa: orNothing(v, "nameTa"),
            nameSi: orNothing(v, "nameSi"),
            minPassengerSeats: Number(v.minPassengerSeats),
            maxPassengerSeats: Number(v.maxPassengerSeats),
            sortOrder: Number(v.sortOrder),
            active: isOn(v, "active"),
          },
        }),
      };
    }
    case "feature": {
      const { entry } = editing;
      return {
        title: entry ? "catalogueEditFeature" : "catalogueAddFeature",
        fields: [
          shortCode,
          name,
          ...translatedNames,
          { name: "group", label: "fieldGroup", type: "select", options: translate(groups) },
          { name: "valueType", label: "fieldValueType", type: "select", options: translate(valueTypes), fixed: true },
          active,
        ],
        values: {
          code: entry?.code ?? "",
          name: entry?.name ?? "",
          nameTa: entry?.nameTa ?? "",
          nameSi: entry?.nameSi ?? "",
          group: entry?.group ?? "",
          valueType: entry?.valueType ?? "BOOLEAN",
          active: entry?.active ?? true,
        },
        schema: z.object({
          code,
          name: required,
          nameTa: optional,
          nameSi: optional,
          group: required,
          valueType: required,
          active: z.boolean(),
        }),
        toChange: (v) => ({
          kind: "feature",
          id: entry?.id,
          body: {
            code: text(v, "code"),
            name: text(v, "name"),
            nameTa: orNothing(v, "nameTa"),
            nameSi: orNothing(v, "nameSi"),
            group: text(v, "group") as Feature["group"],
            valueType: text(v, "valueType") as Feature["valueType"],
            active: isOn(v, "active"),
          },
        }),
      };
    }
  }
}
