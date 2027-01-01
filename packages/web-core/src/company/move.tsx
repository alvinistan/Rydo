import type { components } from "@marketplace/api-client";
import { Button, Facts, Panel, Pill, type PillTone, Scroll } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { type ReactNode, useState } from "react";
import { useTranslation } from "react-i18next";
import { useDates, useMoney } from "../dates";
import { usePlaceName } from "../place-field";

export type MovePlan = components["schemas"]["MovePlan"];
export type MoveTarget = components["schemas"]["MoveTarget"];
export type MoveAnswer = components["schemas"]["MovedBooking"]["answer"];

const problems = {
  OFF: "moveOff",
  NOT_ON_SALE: "moveNotOnSale",
  NO_PASSENGERS: "moveNobody",
  TOO_LATE: "moveTooLate",
  NO_TRIP: "moveNoTrip",
} as const satisfies Record<NonNullable<MovePlan["problem"]>, MessageKey>;

export const moveErrors = {
  TRANSFERS_OFF: "moveOff",
  NO_PASSENGERS: "moveNobody",
  TRIP_NOT_POSSIBLE: "errorMoveGone",
  NOT_ENOUGH_SEATS: "errorMoveGone",
  TOO_LATE: "moveTooLate",
} as const satisfies Record<string, MessageKey>;

const answers = {
  WAITING: ["moveCanRefuse", "wait"],
  ACCEPTED: ["moveAccepted", "good"],
  OTHER_TRIP: ["moveChoseOther", "good"],
  REFUSED: ["moveRefused", "bad"],
  NONE: ["moveNoAnswer", "plain"],
} as const satisfies Record<MoveAnswer, [MessageKey, PillTone]>;

export function AnswerPill({ answer, until }: { answer: MoveAnswer; until: string }) {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const [text, tone] = answers[answer];
  return <Pill tone={tone}>{t(text, { time: dayTime(until) })}</Pill>;
}

export function MoveTable({ head, rows }: { head: MessageKey[]; rows: { key: string; cells: ReactNode[] }[] }) {
  const { t } = useTranslation();
  return (
    <Scroll>
      <table className="w-full min-w-xl border-collapse text-left">
        <thead className="text-sm text-muted">
          <tr>
            {head.map((label) => (
              <th key={label} scope="col" className="border-b border-line py-2 pr-4 font-semibold">
                {t(label)}
              </th>
            ))}
          </tr>
        </thead>
        <tbody>
          {rows.map((row) => (
            <tr key={row.key}>
              {row.cells.map((cell, index) => (
                <td key={head[index]} className="border-b border-line py-2 pr-4 align-middle">
                  {cell}
                </td>
              ))}
            </tr>
          ))}
        </tbody>
      </table>
    </Scroll>
  );
}

type Props = {
  plan: MovePlan;
  title: string;
  busy: boolean;
  onMove: (toTripId: string) => void;
  failure: ReactNode;
  /** The way back without a move. */
  stay: ReactNode;
  /** More about the chosen van, such as the money. */
  about?: (target: MoveTarget) => ReactNode;
  /** More after a move. */
  after?: ReactNode;
};

/** Moves all passengers of a trip with few bookings to another van, and shows what they answered. */
export function MoveView({ plan, title, busy, onMove, failure, stay, about, after }: Props) {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const { name } = usePlaceName();
  const [chosen, setChosen] = useState<string>();
  const possible = plan.targets.filter((target) => target.possible);
  const target = possible.find((one) => one.tripId === chosen) ?? possible[0];
  return (
    <div className="flex max-w-6xl flex-col gap-5">
      <div>
        <h1 className="text-2xl font-bold">{title}</h1>
        <p className="text-muted">{`${dayTime(plan.departsAt)}, ${name(plan.from)} – ${name(plan.to)}`}</p>
      </div>
      {plan.moved.length > 0 && <Answers plan={plan} />}
      {plan.moved.length > 0 && after}
      {failure}
      {plan.problem && plan.moved.length === 0 && (
        <p role="status" className="rounded-xl bg-orange/10 p-4 text-orange-text">
          {t(problems[plan.problem])}
        </p>
      )}
      {plan.bookings.length > 0 && (
        <div className="grid items-start gap-5 lg:grid-cols-[2fr_1fr]">
          <div className="flex min-w-0 flex-col gap-5">
            {plan.targets.length > 0 && <Vans plan={plan} chosen={target?.tripId} onChoose={setChosen} />}
            <Panel title={t("moveWho")}>
              <MoveTable
                head={["moveBooking", "ticketPassenger", "moveSeatNow", "moveSeatNew"]}
                rows={plan.bookings.map((booking, index) => ({ key: booking.reference ?? booking.seats, cells: [booking.reference ?? "–", booking.passenger ?? t("privHidden"), booking.seats, target?.newSeats[index] ?? ""] }))}
              />
            </Panel>
            {target && about?.(target)}
          </div>
          <div className="flex min-w-0 flex-col gap-5">
            <FewSeats plan={plan} />
            {target && !plan.problem && (
              <Consequences plan={plan} target={target}>
                <Button disabled={busy} onClick={() => onMove(target.tripId)}>
                  {t("moveButton", { count: plan.passengers })}
                </Button>
                {stay}
              </Consequences>
            )}
          </div>
        </div>
      )}
      {(plan.bookings.length === 0 || !target || plan.problem) && <div className="flex">{stay}</div>}
    </div>
  );
}

function Vans({ plan, chosen, onChoose }: { plan: MovePlan; chosen: string | undefined; onChoose: (id: string) => void }) {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  return (
    <Panel title={t("moveWhich")}>
      <fieldset className="flex flex-col gap-3">
        <legend className="sr-only">{t("moveWhich")}</legend>
        {plan.targets
          .filter((target) => target.possible)
          .map((target) => (
            <label key={target.tripId} className="flex min-h-11 cursor-pointer items-center gap-3 rounded-xl border border-line p-4 has-checked:border-blue has-checked:bg-blue/5">
              <input type="radio" name="van" className="size-5 shrink-0 accent-blue" checked={target.tripId === chosen} onChange={() => onChoose(target.tripId)} />
              <span>
                <span className="block font-semibold">{`${target.company}, ${target.vehicle}`}</span>
                <span className="block text-muted">
                  {t("moveTarget", { time: dayTime(target.departsAt), sold: target.seats - target.freeSeats, seats: target.seats, free: target.freeSeats })}
                </span>
              </span>
            </label>
          ))}
      </fieldset>
      {plan.targets
        .filter((target) => !target.possible)
        .map((target) => (
          <p key={target.tripId} className="rounded-xl bg-canvas p-4 text-muted">
            {t("moveNotPossible", { company: target.company, free: target.freeSeats, count: plan.passengers })}
          </p>
        ))}
    </Panel>
  );
}

function FewSeats({ plan }: { plan: MovePlan }) {
  const { t, i18n } = useTranslation();
  const { dayTime } = useDates();
  const hours = (new Date(plan.departsAt).getTime() - new Date(plan.until).getTime()) / 3_600_000;
  return (
    <Panel title={t("moveFew")}>
      <Facts
        rows={[
          [t("tripSeatsSold"), t("tripSold", { sold: plan.passengers, count: plan.seats })],
          [t("moveMinimum"), t("ownNone")],
          [t("moveUntil"), dayTime(plan.until)],
        ]}
      />
      <p className="text-sm text-muted">{t("moveUntilHelp", { hours: new Intl.NumberFormat(i18n.language, { maximumFractionDigits: 1 }).format(hours) })}</p>
    </Panel>
  );
}

function Consequences({ plan, target, children }: { plan: MovePlan; target: MoveTarget; children: ReactNode }) {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const money = useMoney();
  const { mayRefuse, mayChooseOther, withoutAnswer, answerUntilHours } = plan.terms;
  const until = new Date(new Date(target.departsAt).getTime() - answerUntilHours * 3_600_000);
  const choice = mayRefuse && mayChooseOther ? "moveTellBoth" : mayRefuse ? "moveTellRefuse" : mayChooseOther ? "moveTellOther" : undefined;
  return (
    <Panel title={t("moveHappens")}>
      <Facts
        rows={[
          [t("moveWith"), target.company],
          [t("moveExtra"), money(0)],
          [t("moveGetMoved"), target.money ? undefined : money(target.firstCompanyGets)],
          [t("moveGetRuns"), target.money ? undefined : money(plan.earnsIfRuns)],
        ]}
      />
      <p className="text-sm text-muted">
        {[t("moveTell"), choice && t(choice, { time: dayTime(until) }), choice && t(withoutAnswer === "ACCEPT" ? "moveSilentTravel" : "moveSilentRefund")].filter(Boolean).join(" ")}
      </p>
      {children}
    </Panel>
  );
}

function Answers({ plan }: { plan: MovePlan }) {
  const { t } = useTranslation();
  const open = plan.moved.filter((booking) => booking.answer === "WAITING").length;
  const { mayRefuse, mayChooseOther, refundPercent, withoutAnswer } = plan.terms;
  return (
    <>
      <p role="status" className="rounded-xl bg-green/10 p-4 font-semibold text-green-text">
        {[t("moveDone"), open > 0 && t("moveOpen", { count: open })].filter(Boolean).join(" ")}
      </p>
      <Panel title={t("moveAnswers")}>
        <MoveTable
          head={["moveBooking", "ticketPassenger", "moveBefore", "moveNow", "moveAnswer"]}
          rows={plan.moved.map((booking) => ({
            key: booking.reference ?? booking.fromSeats,
            cells: [
              booking.reference ?? "–",
              booking.passenger ?? "–",
              t("moveCompanySeat", { company: plan.company, seat: booking.fromSeats }),
              booking.seats && t("moveCompanySeat", { company: booking.company, seat: booking.seats }),
              <AnswerPill key="answer" answer={booking.answer} until={booking.answerBy} />,
            ],
          }))}
        />
      </Panel>
      <Panel title={t("moveRules")}>
        <Facts
          rows={[
            [t("moveYes"), t("moveTravels")],
            [t("moveOther"), mayChooseOther ? t("moveOtherMeans") : undefined],
            [t("moveRefund"), mayRefuse ? t("moveRefundMeans", { percent: refundPercent }) : undefined],
            [t("moveNoAnswer"), t(withoutAnswer === "ACCEPT" ? "moveTravels" : "moveRefund")],
          ]}
        />
      </Panel>
    </>
  );
}
