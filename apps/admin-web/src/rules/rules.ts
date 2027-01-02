import type { components } from "@marketplace/api-client";
import type { MessageKey } from "@marketplace/localization";
import { type Charge, chargeKinds } from "@marketplace/web-core";

type Schemas = components["schemas"];
export type Rule = Schemas["BusinessRule"];
export type Changes = Schemas["BusinessRuleChanges"];
export type Scope = Changes["scope"];
type Value = Rule["value"];

/** One step of the refund after cancelling. The last one has 0 hours. */
export interface RefundStep {
  hours: string;
  percent: string;
}

/** What the form holds: text for inputs, true or false for ticks. */
export interface RuleForm {
  percent: string;
  steps: RefundStep[];
  frequency: string;
  weekday: string;
  dayOfMonth: string;
  minimumAmount: string;
  hoursAfterTrip: string;
  automatic: string;
  cash: boolean;
  transferHours: string;
  canRefuse: boolean;
  offerOther: boolean;
  refusalRefund: string;
  answerHours: string;
  withoutAnswer: string;
  difference: string;
  lowestPrice: string;
  highestPrice: string;
  passengerFee: string;
  holdMinutes: string;
  detour: string;
}

export const scopes = {
  EVERYONE: "scopeEveryone",
  SEAT_RESERVATION: "scopeSeats",
  FULL_VAN_HIRE: "scopeVan",
  CAR_SHARING: "scopeCarSharing",
} as const satisfies Record<Scope, MessageKey>;

export const products: Record<string, MessageKey> = {
  RETURN_TRIP: "scopeReturnTrips",
  SCHEDULED: "scopeDailyVans",
  PRIVATE_HIRE: "scopeVan",
  CAR_SHARING: "scopeCarSharing",
};

export const ruleNames: Record<string, MessageKey> = {
  COMMISSION: "ruleCommission",
  CANCELLATION: "ruleCancelling",
  PAYOUT: "rulePayout",
  CASH_PAYMENT: "ruleCash",
  EXTRA_CHARGES: "extraMany",
  PASSENGER_CHANGES: "manageRules",
  TRANSFER_DEADLINE: "ruleDeadline",
  TRANSFER_REFUSAL: "ruleRefusal",
  TRANSFER_DIFFERENCE: "ruleDifference",
  CS_SEAT_PRICE: "ruleSeatPrice",
  CS_PASSENGER_FEE: "ruleFee",
  CS_SEAT_HOLD: "ruleHold",
  CS_DETOUR: "ruleDetour",
};

export const frequencies = {
  DAILY: "ruleDaily",
  WEEKLY: "ruleWeekly",
  FORTNIGHTLY: "ruleFortnightly",
  MONTHLY: "ruleMonthly",
} as const satisfies Record<string, MessageKey>;

/** Only seats in vans can be moved. Car Sharing has its own payouts and rules, and no cash. */
export function allowed(key: string, scope: Scope) {
  if (key.startsWith("CS_")) return scope === "CAR_SHARING";
  if (key.startsWith("TRANSFER_")) return scope === "EVERYONE" || scope === "SEAT_RESERVATION";
  if (key === "EXTRA_CHARGES" || key === "PASSENGER_CHANGES") return scope === "EVERYONE";
  if (key === "PAYOUT") return scope === "EVERYONE" || scope === "CAR_SHARING";
  return key !== "CASH_PAYMENT" || scope !== "CAR_SHARING";
}

/** A rule for one company or service can end, and then the general rule applies. Car Sharing's own rules have no general one. */
export const canEnd = (rule: Rule) =>
  rule.status === "CURRENT" && (rule.ownerId !== undefined || (rule.productType !== undefined && !rule.key.startsWith("CS_")));

const firstProduct = {
  EVERYONE: undefined,
  SEAT_RESERVATION: "RETURN_TRIP",
  FULL_VAN_HIRE: "PRIVATE_HIRE",
  CAR_SHARING: "CAR_SHARING",
} as const;

/** The values that apply now. A rule for the company wins, then the rule for the service, then the general one. */
export function currentValues(rules: Rule[], scope: Scope, company?: string): Record<string, Value> {
  const now = rules.filter((rule) => rule.status === "CURRENT");
  const values: Record<string, Value> = {};
  for (const key of Object.keys(ruleNames)) {
    const find = (owner: string | undefined) => {
      const same = now.filter((rule) => rule.key === key && rule.ownerId === owner);
      return same.find((rule) => rule.productType === firstProduct[scope]) ?? same.find((rule) => !rule.productType);
    };
    const found = (company && find(company)) || find(undefined);
    if (found) values[key] = found.value;
  }
  return values;
}

function differenceOf(value: Value | undefined) {
  if (value?.method === "EACH_TIME") return "EACH_TIME";
  return String(value?.platformPercent ?? 100);
}

/** Rules from before the steps have one free time and one part after it. */
function stepsOf(value: Value | undefined): { hoursBefore: number; percent: number }[] {
  if (Array.isArray(value?.steps)) return value.steps;
  return value ? [{ hoursBefore: Number(value.freeUntilHours), percent: 100 }, { hoursBefore: 0, percent: Number(value.lateRefundPercent) }] : [];
}

/** Fewer hours in each step, and not more refund. */
export const stepsFit = (steps: RefundStep[]) =>
  steps.length > 0 &&
  steps.length <= 10 &&
  Number(steps.at(-1)?.hours) === 0 &&
  steps.every(({ hours, percent }, i) => {
    const before = steps[i - 1];
    if (!/^\d{1,4}$/.test(hours.trim()) || Number(hours) > 8760 || !/^\d+(\.\d{1,2})?$/.test(percent.trim()) || Number(percent) > 100) return false;
    return !before || (Number(hours) < Number(before.hours) && Number(percent) <= Number(before.percent));
  });

export function toForm(values: Record<string, Value>): RuleForm {
  const text = (key: string, field: string, otherwise = "") => String(values[key]?.[field] ?? otherwise);
  return {
    percent: text("COMMISSION", "percent"),
    steps: stepsOf(values.CANCELLATION).map(({ hoursBefore, percent }) => ({ hours: String(hoursBefore), percent: String(percent) })),
    frequency: text("PAYOUT", "frequency"),
    weekday: text("PAYOUT", "weekday", "5"),
    dayOfMonth: text("PAYOUT", "dayOfMonth", "1"),
    minimumAmount: text("PAYOUT", "minimumAmount"),
    hoursAfterTrip: text("PAYOUT", "hoursAfterTrip"),
    automatic: text("PAYOUT", "automatic"),
    cash: values.CASH_PAYMENT?.enabled === true,
    transferHours: text("TRANSFER_DEADLINE", "hoursBeforeDeparture"),
    canRefuse: values.TRANSFER_REFUSAL?.allowed === true,
    offerOther: values.TRANSFER_REFUSAL?.offerOtherTrip === true,
    refusalRefund: text("TRANSFER_REFUSAL", "refundPercent"),
    answerHours: text("TRANSFER_REFUSAL", "answerUntilHours"),
    withoutAnswer: text("TRANSFER_REFUSAL", "withoutAnswer"),
    difference: differenceOf(values.TRANSFER_DIFFERENCE),
    lowestPrice: text("CS_SEAT_PRICE", "minimum"),
    highestPrice: text("CS_SEAT_PRICE", "maximum"),
    passengerFee: text("CS_PASSENGER_FEE", "amount"),
    holdMinutes: text("CS_SEAT_HOLD", "minutes"),
    detour: text("CS_DETOUR", "maxKm"),
  };
}

export function toValues(form: RuleForm): Record<string, Value> {
  return {
    COMMISSION: { percent: Number(form.percent) },
    CANCELLATION: { steps: form.steps.map(({ hours, percent }) => ({ hoursBefore: Number(hours), percent: Number(percent) })) },
    PAYOUT: {
      frequency: form.frequency,
      ...(form.frequency === "WEEKLY" || form.frequency === "FORTNIGHTLY" ? { weekday: Number(form.weekday) } : {}),
      ...(form.frequency === "MONTHLY" ? { dayOfMonth: Number(form.dayOfMonth) } : {}),
      minimumAmount: Number(form.minimumAmount),
      hoursAfterTrip: Number(form.hoursAfterTrip),
      automatic: form.automatic === "true",
    },
    CASH_PAYMENT: { enabled: form.cash },
    TRANSFER_DEADLINE: { hoursBeforeDeparture: Number(form.transferHours) },
    TRANSFER_REFUSAL: {
      allowed: form.canRefuse,
      refundPercent: Number(form.refusalRefund),
      offerOtherTrip: form.offerOther,
      answerUntilHours: Number(form.answerHours),
      withoutAnswer: form.withoutAnswer,
    },
    TRANSFER_DIFFERENCE:
      form.difference === "EACH_TIME"
        ? { method: "EACH_TIME" }
        : { method: "SHARE", platformPercent: Number(form.difference), firstCompanyPercent: 100 - Number(form.difference) },
    CS_SEAT_PRICE: {
      ...(form.lowestPrice.trim() ? { minimum: Number(form.lowestPrice) } : {}),
      ...(form.highestPrice.trim() ? { maximum: Number(form.highestPrice) } : {}),
    },
    CS_PASSENGER_FEE: { amount: Number(form.passengerFee) },
    CS_SEAT_HOLD: { minutes: Number(form.holdMinutes) },
    CS_DETOUR: { maxKm: Number(form.detour) },
  };
}

/** Only what differs is sent, so an untouched rule never gets a new date. */
export function changedRules(before: RuleForm, after: RuleForm, scope: Scope): Changes["changes"] {
  const old = toValues(before);
  return Object.entries(toValues(after))
    .filter(([key, value]) => allowed(key, scope) && JSON.stringify(value) !== JSON.stringify(old[key]))
    .map(([key, value]) => ({ key, value }));
}

const ranges: Partial<Record<keyof RuleForm, [rule: string, least: number, most: number]>> = {
  percent: ["COMMISSION", 0, 100],
  dayOfMonth: ["PAYOUT", 1, 28],
  minimumAmount: ["PAYOUT", 0, 10_000_000],
  hoursAfterTrip: ["PAYOUT", 0, 720],
  transferHours: ["TRANSFER_DEADLINE", 0, 720],
  refusalRefund: ["TRANSFER_REFUSAL", 0, 100],
  answerHours: ["TRANSFER_REFUSAL", 0, 720],
  lowestPrice: ["CS_SEAT_PRICE", 1, 1_000_000],
  highestPrice: ["CS_SEAT_PRICE", 1, 1_000_000],
  passengerFee: ["CS_PASSENGER_FEE", 0, 100_000],
  holdMinutes: ["CS_SEAT_HOLD", 1, 60],
  detour: ["CS_DETOUR", 0, 500],
};
const whole = new Set<string>(["dayOfMonth"]);
const optional = new Set<string>(["lowestPrice", "highestPrice"]);

export function invalidFields(form: RuleForm, scope: Scope): (keyof RuleForm)[] {
  const wrong: (keyof RuleForm)[] = stepsFit(form.steps) ? [] : ["steps"];
  const numbers = (Object.keys(ranges) as (keyof RuleForm)[]).filter((name) => {
    const text = String(form[name]).trim();
    const [rule, least, most] = ranges[name]!;
    if (!allowed(rule, scope) || (optional.has(name) && !text)) return false;
    if (name === "highestPrice" && Number(text) < Number(form.lowestPrice)) return true;
    const format = whole.has(name) ? /^\d+$/ : /^\d+(\.\d{1,2})?$/;
    // Who is moved at the last moment must still have time to answer.
    if (name === "answerHours" && Number(text) >= Number(form.transferHours)) return true;
    return !format.test(text) || Number(text) < least || Number(text) > most;
  });
  return [...wrong, ...numbers];
}

/** A day of the week in the reader's language. 1 is Monday. */
export function weekdayName(day: number, language: string) {
  return new Intl.DateTimeFormat(language, { weekday: "long", timeZone: "UTC" }).format(new Date(Date.UTC(2024, 0, day)));
}

/** Simpler than the type of `t`, which is too deep for TypeScript with this many texts. */
export type Translate = (key: MessageKey, values?: Record<string, string>) => string;

/** One line that says what a rule does. */
export function describe(key: string, value: Value, t: Translate, language: string): string {
  const v = (field: string) => String(value[field]);
  switch (key) {
    case "COMMISSION":
      return `${v("percent")}%`;
    case "CANCELLATION":
      return stepsOf(value).map(({ hoursBefore, percent }) => t("valueRefundStep", { hours: String(hoursBefore), percent: String(percent) })).join(", ");
    case "PAYOUT": {
      const frequency = frequencies[v("frequency") as keyof typeof frequencies];
      const day = value.weekday ? weekdayName(Number(value.weekday), language) : value.dayOfMonth ? v("dayOfMonth") : "";
      return [frequency ? t(frequency) : v("frequency"), day, t(value.automatic ? "ruleAutomatic" : "ruleApproved")].filter(Boolean).join(", ");
    }
    case "EXTRA_CHARGES": {
      const limits = Object.entries(value.limits as Record<Charge["type"], number>).map(([kind, most]) => `${t(chargeKinds[kind as Charge["type"]])} ${most}`);
      return value.enabled ? [t("valueOn"), ...limits].join(", ") : t("valueOff");
    }
    case "PASSENGER_CHANGES":
      return [
        `${t("changeMove")}: ${value.moveAllowed ? t("valueHoursBefore", { hours: v("moveUntilHours") }) : t("valueOff")}`,
        `${t("changeHold")}: ${value.holdAllowed ? t("valueHoursBefore", { hours: v("holdUntilHours") }) : t("valueOff")}`,
        t("valueMonths", { months: v("tokenMonths") }),
      ].join(", ");
    case "CASH_PAYMENT":
      return t(value.enabled ? "valueOn" : "valueOff");
    case "TRANSFER_DEADLINE":
      return t("valueHoursBefore", { hours: v("hoursBeforeDeparture") });
    case "TRANSFER_REFUSAL":
      return value.allowed ? t("valueRefusal", { percent: v("refundPercent") }) : t("valueRefusalOff");
    case "TRANSFER_DIFFERENCE":
      if (value.method === "EACH_TIME") return t("ruleEachTime");
      if (value.platformPercent === 100) return t("rulePlatformGets");
      if (value.platformPercent === 0) return t("ruleFirstGets");
      return t("ruleSharedOther", { platform: v("platformPercent"), first: v("firstCompanyPercent") });
    case "CS_SEAT_PRICE": {
      const limits = [value.minimum && t("valueFrom", { amount: v("minimum") }), value.maximum && t("valueUpTo", { amount: v("maximum") })];
      return limits.filter(Boolean).join(", ") || t("valueOwnersDecide");
    }
    case "CS_PASSENGER_FEE":
      return t("valueFee", { amount: v("amount") });
    case "CS_SEAT_HOLD":
      return t("valueMinutes", { minutes: v("minutes") });
    case "CS_DETOUR":
      return t("valueKm", { km: v("maxKm") });
    default:
      return JSON.stringify(value);
  }
}
