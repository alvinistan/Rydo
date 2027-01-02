import { Button, Card } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { Failure, Field, useDates, useMoney, Waiting } from "@marketplace/web-core";
import { useMutation, useQuery } from "@tanstack/react-query";
import { type ReactNode, useState } from "react";
import { useTranslation } from "react-i18next";
import { errors, type Trip, type Trips, useFresh } from "./api";

interface StepProps {
  title: string;
  /** The button that opens the question. */
  button: string;
  question: string;
  yes: MessageKey;
  ready?: boolean;
  run: (reason: string) => Promise<unknown>;
  done: () => void;
  children?: ReactNode;
}

/** One change of a booking: a reason first, then a question, and only then the change. */
export function Step({ title, button, question, yes, ready = true, run, done, children }: StepProps) {
  const { t } = useTranslation();
  const fresh = useFresh();
  const [reason, setReason] = useState("");
  const [asking, setAsking] = useState(false);
  const act = useMutation({
    mutationFn: () => run(reason.trim()),
    onSuccess: done,
    onError: () => setAsking(false),
    onSettled: fresh,
  });
  return (
    <Card className="flex flex-col gap-4 p-5">
      <h2 className="text-lg font-bold">{title}</h2>
      <fieldset disabled={asking} className="flex min-w-0 flex-col gap-4">
        <legend className="sr-only">{title}</legend>
        {children}
        <Field label={t("manageReason")} maxLength={300} value={reason} onChange={(event) => setReason(event.target.value)} />
      </fieldset>
      <Failure error={act.error} own={errors} />
      {asking ? (
        <div role="group" aria-label={question} className="flex flex-col gap-3 rounded-xl bg-orange/10 p-4">
          <p className="font-bold text-orange-text">{question}</p>
          <div className="flex flex-wrap gap-3">
            <Button autoFocus disabled={act.isPending} onClick={() => act.mutate()}>
              {t(yes)}
            </Button>
            <Button variant="outline" disabled={act.isPending} onClick={() => setAsking(false)}>
              {t("manageNo")}
            </Button>
          </div>
        </div>
      ) : (
        <Button
          className="self-start"
          disabled={!ready || !reason.trim()}
          onClick={() => {
            act.reset();
            setAsking(true);
          }}
        >
          {button}
        </Button>
      )}
    </Card>
  );
}

export function HoldStep({ value, until, run, done }: { value: number; until: string; run: (reason: string) => Promise<unknown>; done: () => void }) {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const money = useMoney();
  return (
    <Step title={t("manageHold")} button={t("manageHold")} question={t("manageHoldAsk")} yes="manageHoldYes" run={run} done={done}>
      <p>{t("manageHoldHelp", { amount: money(value) })}</p>
      <p className="text-muted">{t("changeHoldUntil", { time: dayTime(until) })}</p>
    </Step>
  );
}

interface MoveProps {
  of: string;
  title: MessageKey;
  load: (date: string, signal: AbortSignal) => Promise<Trips | undefined>;
  run: (trip: Trip, reason: string) => Promise<unknown>;
  done: () => void;
}

export function MoveStep({ of, title, load, run, done }: MoveProps) {
  const { t } = useTranslation();
  const { dayTime, today } = useDates();
  const money = useMoney();
  const [date, setDate] = useState("");
  const [chosen, setChosen] = useState<string>();
  const { data, error, refetch } = useQuery({ queryKey: ["desk", "trips", of, date], queryFn: ({ signal }) => load(date, signal), retry: false });
  const trip = data?.trips.find((one) => one.tripId === chosen);
  return (
    <Step
      title={t(title)}
      button={t("manageMoveButton")}
      question={trip ? t("manageMoveAsk", { count: data?.seats ?? 0, trip: `${dayTime(trip.departsAt)}, ${trip.company}` }) : ""}
      yes="manageMoveYes"
      ready={trip !== undefined}
      run={(reason) => (trip ? run(trip, reason) : Promise.resolve())}
      done={done}
    >
      <Field label={t("manageDate")} type="date" min={today} value={date} onChange={(event) => setDate(event.target.value)} />
      {!data ? (
        <Waiting part error={error} retry={refetch} own={errors} />
      ) : data.trips.length === 0 ? (
        <p>{t("changeNone")}</p>
      ) : (
        <div role="radiogroup" aria-label={t("changeVans", { count: data.seats })} className="flex flex-col gap-3">
          {data.trips.map((one) => (
            <label key={one.tripId} className="flex min-h-11 cursor-pointer items-center gap-3 rounded-xl border border-line p-4 has-checked:border-blue">
              <input type="radio" name={`trip-${of}`} className="size-5 shrink-0 accent-blue" checked={one === trip} onChange={() => setChosen(one.tripId)} />
              <span className="grow">
                <span className="block font-semibold">{dayTime(one.departsAt)}</span>
                <span className="block text-muted">{[one.company, one.vehicle, t("movedFree", { count: one.freeSeats })].join(", ")}</span>
              </span>
              <span className="text-right">
                <span className="block font-semibold">{money(one.price)}</span>
                {one.toPay > 0 && <span className="block text-sm text-muted">{t("manageToPay", { amount: money(one.toPay) })}</span>}
                {one.back > 0 && <span className="block text-sm text-muted">{t("manageBack", { amount: money(one.back) })}</span>}
              </span>
            </label>
          ))}
        </div>
      )}
      <p className="text-sm text-muted">{t("manageMoveHelp")}</p>
    </Step>
  );
}

export interface RefundChoice {
  byPolicy: boolean;
  refund: number;
  reason: string;
}

interface RefundProps {
  title: MessageKey;
  question: MessageKey;
  yes: MessageKey;
  /** What the passenger paid and can get back at most. */
  paid: number;
  policy: { percent?: number; refund: number };
  run: (choice: RefundChoice) => Promise<unknown>;
  done: () => void;
}

export const ways = { POLICY: "manageByPolicy", FULL: "manageFull", OTHER: "manageOther" } as const satisfies Record<string, MessageKey>;
export type Way = keyof typeof ways;

export function Ways({ way, note, choose }: { way: Way; note: Record<Way, string>; choose: (way: Way) => void }) {
  const { t } = useTranslation();
  return (
    <div role="radiogroup" aria-label={t("refundTitle")} className="flex flex-col gap-3">
      {(Object.keys(ways) as Way[]).map((one) => (
        <label key={one} className="flex min-h-11 cursor-pointer items-center gap-3 rounded-xl border border-line p-4 has-checked:border-blue">
          <input type="radio" name="refund" className="size-5 shrink-0 accent-blue" checked={one === way} onChange={() => choose(one)} />
          <span>
            <span className="block font-semibold">{t(ways[one])}</span>
            <span className="block text-muted">{note[one]}</span>
          </span>
        </label>
      ))}
    </div>
  );
}

export function RefundStep({ title, question, yes, paid, policy, run, done }: RefundProps) {
  const { t } = useTranslation();
  const money = useMoney();
  const [way, setWay] = useState<Way>("POLICY");
  const [amount, setAmount] = useState("");
  const typed = amount.replaceAll(",", "").trim();
  const valid = /^\d+(\.\d{1,2})?$/.test(typed) && Number(typed) <= paid;
  const refund = way === "POLICY" ? policy.refund : way === "FULL" ? paid : Number(typed);
  const note: Record<Way, string> = {
    POLICY: [policy.percent !== undefined && `${policy.percent}%`, money(policy.refund)].filter(Boolean).join(", "),
    FULL: money(paid),
    OTHER: t("manageAtMost", { amount: money(paid) }),
  };
  return (
    <Step
      title={t(title)}
      button={t(title)}
      question={t(question, { amount: money(refund || 0) })}
      yes={yes}
      ready={way !== "OTHER" || valid}
      run={(reason) => run({ byPolicy: way === "POLICY", refund, reason })}
      done={done}
    >
      {paid === 0 ? (
        <p>{t("manageNoMoney")}</p>
      ) : (
        <Ways way={way} note={note} choose={setWay} />
      )}
      {way === "OTHER" && (
        <Field
          label={t("manageAmount")}
          inputMode="decimal"
          value={amount}
          onChange={(event) => setAmount(event.target.value)}
          error={typed && !valid ? t("manageTooMuch") : undefined}
        />
      )}
    </Step>
  );
}
