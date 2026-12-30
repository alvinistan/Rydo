import type { components } from "@marketplace/api-client";
import type { MessageKey } from "@marketplace/localization";

type Schemas = components["schemas"];
export type Rule = Schemas["BusinessRule"];
export type Changes = Schemas["BusinessRuleChanges"];
export type Scope = Changes["scope"];
type Value = Rule["value"];

/** What the form holds: text for inputs, true or false for ticks. */
export interface RuleForm {
  percent: string;
  freeUntilHours: string;
  lateRefundPercent: string;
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
  offers: boolean;
  lowestOffer: string;
  counterOffers: string;
  offerHours: string;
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
  TRANSFER_DEADLINE: "ruleDeadline",
  TRANSFER_REFUSAL: "ruleRefusal",
  TRANSFER_DIFFERENCE: "ruleDifference",
  CS_SEAT_PRICE: "ruleSeatPrice",
  CS_PASSENGER_FEE: "ruleFee",
  CS_NEGOTIATION: "ruleOffers",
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
  if (key === "PAYOUT") return scope === "EVERYONE" || scope === "CAR_SHARING";
  return key !== "CASH_PAYMENT" || scope !== "CAR_SHARING";
}

/** A rule for one service can end, and then the general rule applies. Car Sharing's own rules have no general one. */
export const canEnd = (rule: Rule) => rule.status === "CURRENT" && rule.productType !== undefined && !rule.key.startsWith("CS_");

const firstProduct = {
  EVERYONE: undefined,
  SEAT_RESERVATION: "RETURN_TRIP",
  FULL_VAN_HIRE: "PRIVATE_HIRE",
  CAR_SHARING: "CAR_SHARING",
} as const;

/** The values that apply now: the rule for the service, or else the general one. */
export function currentValues(rules: Rule[], scope: Scope): Record<string, Value> {
  const now = rules.filter((rule) => rule.status === "CURRENT");
  const values: Record<string, Value> = {};
  for (const key of Object.keys(ruleNames)) {
    const own = scope !== "EVERYONE" && now.find((rule) => rule.key === key && rule.productType === firstProduct[scope]);
    const found = own || now.find((rule) => rule.key === key && !rule.productType);
    if (found) values[key] = found.value;
  }
  return values;
}

function differenceOf(value: Value | undefined) {
  if (value?.method === "EACH_TIME") return "EACH_TIME";
  return String(value?.platformPercent ?? 100);
}

export function toForm(values: Record<string, Value>): RuleForm {
  const text = (key: string, field: string, otherwise = "") => String(values[key]?.[field] ?? otherwise);
  return {
    percent: text("COMMISSION", "percent"),
    freeUntilHours: text("CANCELLATION", "freeUntilHours"),
    lateRefundPercent: text("CANCELLATION", "lateRefundPercent"),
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
    offers: values.CS_NEGOTIATION?.enabled === true,
    lowestOffer: text("CS_NEGOTIATION", "lowestOfferPercent"),
    counterOffers: text("CS_NEGOTIATION", "maxCounterOffers"),
    offerHours: text("CS_NEGOTIATION", "answerHours"),
    holdMinutes: text("CS_SEAT_HOLD", "minutes"),
    detour: text("CS_DETOUR", "maxKm"),
  };
}

export function toValues(form: RuleForm): Record<string, Value> {
  return {
    COMMISSION: { percent: Number(form.percent) },
    CANCELLATION: { freeUntilHours: Number(form.freeUntilHours), lateRefundPercent: Number(form.lateRefundPercent) },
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
    CS_NEGOTIATION: {
      enabled: form.offers,
      lowestOfferPercent: Number(form.lowestOffer),
      maxCounterOffers: Number(form.counterOffers),
      answerHours: Number(form.offerHours),
    },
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
  freeUntilHours: ["CANCELLATION", 0, 720],
  lateRefundPercent: ["CANCELLATION", 0, 100],
  dayOfMonth: ["PAYOUT", 1, 28],
  minimumAmount: ["PAYOUT", 0, 10_000_000],
  hoursAfterTrip: ["PAYOUT", 0, 720],
  transferHours: ["TRANSFER_DEADLINE", 0, 720],
  refusalRefund: ["TRANSFER_REFUSAL", 0, 100],
  answerHours: ["TRANSFER_REFUSAL", 0, 720],
  lowestPrice: ["CS_SEAT_PRICE", 1, 1_000_000],
  highestPrice: ["CS_SEAT_PRICE", 1, 1_000_000],
  passengerFee: ["CS_PASSENGER_FEE", 0, 100_000],
  lowestOffer: ["CS_NEGOTIATION", 0, 100],
  counterOffers: ["CS_NEGOTIATION", 0, 20],
  offerHours: ["CS_NEGOTIATION", 1, 720],
  holdMinutes: ["CS_SEAT_HOLD", 1, 60],
  detour: ["CS_DETOUR", 0, 500],
};
const whole = new Set<string>(["dayOfMonth", "counterOffers"]);
const optional = new Set<string>(["lowestPrice", "highestPrice"]);

export function invalidFields(form: RuleForm, scope: Scope): (keyof RuleForm)[] {
  return (Object.keys(ranges) as (keyof RuleForm)[]).filter((name) => {
    const text = String(form[name]).trim();
    const [rule, least, most] = ranges[name]!;
    if (!allowed(rule, scope) || (optional.has(name) && !text)) return false;
    if (name === "highestPrice" && Number(text) < Number(form.lowestPrice)) return true;
    const format = whole.has(name) ? /^\d+$/ : /^\d+(\.\d{1,2})?$/;
    return !format.test(text) || Number(text) < least || Number(text) > most;
  });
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
      return t("valueCancelling", { hours: v("freeUntilHours"), percent: v("lateRefundPercent") });
    case "PAYOUT": {
      const frequency = frequencies[v("frequency") as keyof typeof frequencies];
      const day = value.weekday ? weekdayName(Number(value.weekday), language) : value.dayOfMonth ? v("dayOfMonth") : "";
      return [frequency ? t(frequency) : v("frequency"), day, t(value.automatic ? "ruleAutomatic" : "ruleApproved")].filter(Boolean).join(", ");
    }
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
    case "CS_NEGOTIATION":
      return value.enabled
        ? t("valueOffers", { percent: v("lowestOfferPercent"), count: v("maxCounterOffers"), hours: v("answerHours") })
        : t("valueOff");
    case "CS_SEAT_HOLD":
      return t("valueMinutes", { minutes: v("minutes") });
    case "CS_DETOUR":
      return t("valueKm", { km: v("maxKm") });
    default:
      return JSON.stringify(value);
  }
}
