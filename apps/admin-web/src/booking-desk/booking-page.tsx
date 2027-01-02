import type { components } from "@marketplace/api-client";
import { Button, Facts, Panel, Pill, Status } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { api, MoveTable, useDates, useMoney, usePlaceName, Waiting } from "@marketplace/web-core";
import { useQuery } from "@tanstack/react-query";
import { useState } from "react";
import { useTranslation } from "react-i18next";
import { Link, useParams } from "react-router";
import { actionName } from "../audit/names";
import { paymentStates } from "../money-page";
import { refundReasons, refundStates } from "../refunds-page";
import { HoldStep, MoveStep, type RefundChoice, RefundStep } from "./actions";
import { bookingStates, type Desk, type DeskHold, errors, holdStates, useDesk, useHolds } from "./api";

type Booking = Desk["booking"];
type Action = "hold" | "move" | "cancel" | "use" | "payOut";

const actions = { hold: "manageHold", move: "manageMove", cancel: "manageCancel", use: "manageUse", payOut: "managePayOut" } as const satisfies Record<Action, MessageKey>;
const results = { hold: "manageDidHold", move: "manageDidMove", cancel: "manageDidCancel", use: "manageDidMove", payOut: "manageDidPayOut" } as const satisfies Record<Action, MessageKey>;
const linkStyle = "inline-flex min-h-11 items-center font-semibold text-blue-dark underline";

/** One van booking: what it is, what an admin can do with it, and what was done. */
export function BookingPage() {
  const { reference = "" } = useParams();
  return <One key={reference} reference={reference} />;
}

function One({ reference }: { reference: string }) {
  const { t } = useTranslation();
  const desk = useDesk(reference);
  const holds = useHolds();
  const [did, setDid] = useState<Action>();
  if (!desk.data || !holds.data) {
    return <Waiting error={desk.error ?? holds.error} retry={() => Promise.all([desk.refetch(), holds.refetch()])} own={errors} />;
  }
  const { booking, passenger } = desk.data;
  const ticket = holds.data.find((one) => one.hold.booking.reference === booking.reference);
  return (
    <div className="flex max-w-6xl flex-col gap-5">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <h1 className="text-2xl font-bold">{t("bookedReference", { reference: booking.reference })}</h1>
        <Button asChild variant="outline">
          <Link to={`/bookings?person=${passenger.id}`}>{t("manageToPerson")}</Link>
        </Button>
      </div>
      <div aria-live="polite">{did && <Status tone="success">{t(results[did])}</Status>}</div>
      <div className="grid items-start gap-5 xl:grid-cols-[1fr_22rem]">
        <div className="flex min-w-0 flex-col gap-5">
          <Details desk={desk.data} held={ticket?.hold.status === "HELD"} />
          <Actions key={`${booking.status} ${ticket?.hold.status}`} booking={booking} ticket={ticket} done={setDid} />
          <History reference={booking.reference} />
        </div>
        <div className="flex min-w-0 flex-col gap-5">
          <Refunds reference={booking.reference} />
          <Payments reference={booking.reference} />
          <Ticket ticket={ticket} />
          <p className="rounded-xl bg-blue/10 p-4 text-sm">{t("manageWarning")}</p>
        </div>
      </div>
    </div>
  );
}

function Details({ desk: { booking, passenger }, held }: { desk: Desk; held: boolean }) {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const money = useMoney();
  const { name } = usePlaceName();
  const [text, tone] = held ? holdStates.HELD : booking.replacedBy ? (["mineMoved", "plain"] as const) : bookingStates[booking.status];
  const seats = booking.passengers.map((one) => one.seatNo).filter(Boolean).join(", ");
  return (
    <Panel title={t("moveBooking")} action={<Pill tone={tone}>{t(text)}</Pill>}>
      <Facts
        rows={[
          [t("ticketPassenger"), [passenger.fullName, passenger.phone].filter(Boolean).join(", ")],
          [t("nicNumber"), passenger.nicEnding && t("manageNicEnding", { ending: passenger.nicEnding })],
          [t("caseTrip"), `${dayTime(booking.departsAt)}, ${name(booking.from)} → ${name(booking.to)}`],
          [t("movedCompany"), [booking.company, booking.registrationNumber].filter(Boolean).join(", ")],
          [t("goPassengers"), booking.passengers.map((one) => one.fullName).join(", ")],
          [t("holdSeats"), seats || String(booking.passengerCount)],
          [t("manageFare"), [money(booking.fare), booking.paymentMethod === "CASH" && t("bookingsCash")].filter(Boolean).join(", ")],
          [t("changeCredit"), booking.credit ? money(booking.credit) : undefined],
          [t("movedMore"), booking.due && booking.status === "PENDING_PAYMENT" ? money(booking.due) : undefined],
        ]}
      />
      {booking.replacedBy && (
        <Link to={`/bookings/${booking.replacedBy.reference}`} className={linkStyle}>
          {t("bookedReference", { reference: booking.replacedBy.reference })}
        </Link>
      )}
    </Panel>
  );
}

/** What is possible now. The server checks it again. */
function possible(booking: Booking, ticket: DeskHold | undefined): Action[] {
  if (ticket) return ticket.hold.status === "HELD" ? ["use", "payOut"] : ticket.hold.status === "EXPIRED" ? ["payOut"] : [];
  if (booking.status === "PENDING_PAYMENT") return ["cancel"];
  const open = (until: string | undefined) => until !== undefined && new Date(until) > new Date();
  // An admin can do this too while it is switched off for passengers, but not later than they can.
  return [
    ...(open(booking.options?.holdUntil) ? (["hold"] as const) : []),
    ...(open(booking.options?.moveUntil) ? (["move"] as const) : []),
    ...(booking.cancellation ? (["cancel"] as const) : []),
  ];
}

function Actions({ booking, ticket, done }: { booking: Booking; ticket: DeskHold | undefined; done: (action: Action) => void }) {
  const { t } = useTranslation();
  const [action, setAction] = useState<Action>();
  const list = possible(booking, ticket);
  const booked = { path: { reference: booking.reference } };
  const held = { path: { token: ticket?.hold.token ?? "" } };
  const onDate = (date: string) => (date ? { date } : {});
  const finish = () => action && done(action);
  return (
    <>
      <Panel title={t("manageWhat")}>
        {list.length === 0 ? (
          <p className="text-muted">{t("manageNothing")}</p>
        ) : (
          <div className="flex flex-wrap gap-3">
            {list.map((one) => (
              <Button key={one} variant="outline" aria-pressed={one === action} className="aria-pressed:border-blue aria-pressed:bg-blue/10" onClick={() => setAction(one)}>
                {t(actions[one])}
              </Button>
            ))}
          </div>
        )}
      </Panel>
      {action === "hold" && booking.options && (
        <HoldStep
          value={booking.fare}
          until={booking.options.holdUntil}
          run={(reason) => api.POST("/api/v1/admin/bookings/{reference}/hold", { params: booked, body: { reason } })}
          done={finish}
        />
      )}
      {action === "move" && (
        <MoveStep
          of={booking.reference}
          title="manageMove"
          load={async (date, signal) => (await api.GET("/api/v1/admin/bookings/{reference}/change/trips", { params: { ...booked, query: onDate(date) }, signal })).data}
          run={({ tripId, price }, reason) => api.POST("/api/v1/admin/bookings/{reference}/change", { params: booked, body: { tripId, price, reason } })}
          done={finish}
        />
      )}
      {action === "cancel" && (
        <RefundStep
          title="manageCancel"
          question="manageCancelAsk"
          yes="manageCancelYes"
          paid={booking.status === "PENDING_PAYMENT" || booking.paymentMethod === "CASH" ? 0 : booking.fare}
          policy={{ percent: booking.cancellation?.percent, refund: booking.cancellation?.refund ?? 0 }}
          run={(body: RefundChoice) => api.POST("/api/v1/admin/bookings/{reference}/cancel", { params: booked, body })}
          done={finish}
        />
      )}
      {action === "use" && ticket && (
        <MoveStep
          of={ticket.hold.token}
          title="manageUse"
          load={async (date, signal) => (await api.GET("/api/v1/admin/ticket-holds/{token}/trips", { params: { ...held, query: onDate(date) }, signal })).data}
          run={({ tripId, price }, reason) => api.POST("/api/v1/admin/ticket-holds/{token}/use", { params: held, body: { tripId, price, reason } })}
          done={finish}
        />
      )}
      {action === "payOut" && ticket && (
        <RefundStep
          title="managePayOut"
          question="managePayOutAsk"
          yes="managePayOutYes"
          paid={ticket.hold.value}
          policy={{ refund: ticket.refund }}
          run={(body: RefundChoice) => api.POST("/api/v1/admin/ticket-holds/{token}/refund", { params: held, body })}
          done={finish}
        />
      )}
    </>
  );
}

/** From the audit log: who did what with this booking, when and why. */
export function History({ reference }: { reference: string }) {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const { data, error, refetch } = useQuery({
    queryKey: ["desk", "log", reference],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/admin/audit-log", { params: { query: { text: reference } }, signal })).data?.entries ?? [],
    retry: false,
  });
  const byAdmins = data?.filter((entry) => entry.actorRole === "ADMIN");
  return (
    <Panel title={t("manageHistory")}>
      {!byAdmins ? (
        <Waiting part error={error} retry={refetch} own={errors} />
      ) : (
        <MoveTable
          head={["auditWhen", "auditWho", "auditWhat", "auditWhy"]}
          rows={byAdmins.map((entry) => ({ key: entry.id, cells: [dayTime(entry.at), entry.actor ?? t("auditSystem"), actionName(t, entry.action), entry.reason ?? ""] }))}
        />
      )}
    </Panel>
  );
}

function Refunds({ reference }: { reference: string }) {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const money = useMoney();
  const { data, error, refetch } = useQuery({
    queryKey: ["refunds", reference],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/admin/bookings/{reference}/refunds", { params: { path: { reference } }, signal })).data ?? ([] as components["schemas"]["AdminRefund"][]),
    retry: false,
  });
  return (
    <Panel title={t("adminRefunds")}>
      {!data ? (
        <Waiting part error={error} retry={refetch} own={errors} />
      ) : data.length === 0 ? (
        <p className="text-muted">{t("manageNoRefund")}</p>
      ) : (
        <ul className="flex flex-col gap-3">
          {data.map((refund) => {
            const [text, tone] = refundStates[refund.status];
            return (
              <li key={refund.id} className="flex flex-col items-start gap-1">
                <span className="font-semibold">{money(refund.amount)}</span>
                <Pill tone={tone}>{t(text)}</Pill>
                <span className="text-sm text-muted">{[t(refundReasons[refund.reason]), dayTime(refund.createdAt)].join(", ")}</span>
              </li>
            );
          })}
        </ul>
      )}
      {data && data.length > 0 && (
        <Link to="/refunds" className={linkStyle}>
          {t("manageAllRefunds")}
        </Link>
      )}
    </Panel>
  );
}

function Payments({ reference }: { reference: string }) {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const money = useMoney();
  const { data, error, refetch } = useQuery({
    queryKey: ["payments", reference],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/admin/bookings/{reference}/payments", { params: { path: { reference } }, signal })).data,
    retry: false,
  });
  return (
    <Panel title={t("manageMoney")}>
      {!data ? (
        <Waiting part error={error} retry={refetch} own={errors} />
      ) : data.length === 0 ? (
        <p className="text-muted">{t("paymentsNone")}</p>
      ) : (
        <ul className="flex flex-col gap-3">
          {data.map((payment) => {
            const [text, tone] = paymentStates[payment.status];
            return (
              <li key={payment.id} className="flex flex-col items-start gap-1">
                <span className="font-semibold">{money(payment.amount)}</span>
                <Pill tone={tone}>{t(text)}</Pill>
                <span className="text-sm text-muted">{[payment.extraCharge && t("paymentsExtra"), dayTime(payment.createdAt), payment.reference].filter(Boolean).join(", ")}</span>
              </li>
            );
          })}
        </ul>
      )}
      <Link to={`/bookings/${reference}/money`} className={linkStyle}>
        {t("moneyRecord")}
      </Link>
    </Panel>
  );
}

function Ticket({ ticket }: { ticket: DeskHold | undefined }) {
  const { t } = useTranslation();
  const { dayOf } = useDates();
  const money = useMoney();
  return (
    <Panel title={t("manageTicket")}>
      {ticket ? (
        <>
          <Facts
            rows={[
              [t("manageToken"), ticket.hold.token],
              [t("holdStatus"), t(holdStates[ticket.hold.status][0])],
              [t("holdValue"), money(ticket.hold.value)],
              [t("holdUntil"), dayOf(ticket.hold.validUntil)],
            ]}
          />
          <Link to="/ticket-holds" className={linkStyle}>
            {t("manageAllHolds")}
          </Link>
        </>
      ) : (
        <p className="text-muted">{t("manageNotHeld")}</p>
      )}
    </Panel>
  );
}
