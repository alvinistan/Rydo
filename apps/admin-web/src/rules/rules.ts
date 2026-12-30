import type { components } from "@marketplace/api-client";
import type { MessageKey } from "@marketplace/localization";
import type { useTranslation } from "react-i18next";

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
}

export const scopes = {
  EVERYONE: "scopeEveryone",
  SEAT_RESERVATION: "scopeSeats",
  FULL_VAN_HIRE: "scopeVan",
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
};

export const frequencies = {
  DAILY: "ruleDaily",
  WEEKLY: "ruleWeekly",
  FORTNIGHTLY: "ruleFortnightly",
  MONTHLY: "ruleMonthly",
} as const satisfies Record<string, MessageKey>;

/** A payout covers all trips of a company, and only seats can be moved. */
export function allowed(key: string, scope: Scope) {
  return !(key === "PAYOUT" && scope !== "EVERYONE") && !(key.startsWith("TRANSFER_") && scope === "FULL_VAN_HIRE");
}

const firstProduct = { EVERYONE: undefined, SEAT_RESERVATION: "RETURN_TRIP", FULL_VAN_HIRE: "PRIVATE_HIRE" } as const;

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
  };
}

/** Only what differs is sent, so an untouched rule never gets a new date. */
export function changedRules(before: RuleForm, after: RuleForm, scope: Scope): Changes["changes"] {
  const old = toValues(before);
  return Object.entries(toValues(after))
    .filter(([key, value]) => allowed(key, scope) && JSON.stringify(value) !== JSON.stringify(old[key]))
    .map(([key, value]) => ({ key, value }));
}

const ranges: Partial<Record<keyof RuleForm, [number, number]>> = {
  percent: [0, 100],
  freeUntilHours: [0, 720],
  lateRefundPercent: [0, 100],
  dayOfMonth: [1, 28],
  minimumAmount: [0, 10_000_000],
  hoursAfterTrip: [0, 720],
  transferHours: [0, 720],
  refusalRefund: [0, 100],
  answerHours: [0, 720],
};
const whole = new Set<string>(["dayOfMonth"]);

export function invalidFields(form: RuleForm): (keyof RuleForm)[] {
  return (Object.keys(ranges) as (keyof RuleForm)[]).filter((name) => {
    const text = String(form[name]).trim();
    const [least, most] = ranges[name]!;
    const format = whole.has(name) ? /^\d+$/ : /^\d+(\.\d{1,2})?$/;
    return !format.test(text) || Number(text) < least || Number(text) > most;
  });
}

/** A day of the week in the reader's language. 1 is Monday. */
export function weekdayName(day: number, language: string) {
  return new Intl.DateTimeFormat(language, { weekday: "long", timeZone: "UTC" }).format(new Date(Date.UTC(2024, 0, day)));
}

type Translate = ReturnType<typeof useTranslation>["t"];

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
    default:
      return JSON.stringify(value);
  }
}
