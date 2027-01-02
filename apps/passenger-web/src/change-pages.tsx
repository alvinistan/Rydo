import type { components } from "@marketplace/api-client";
import { Button, Card, Facts, Pill } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { api, Failure, Field, useDates, useMoney, usePlaceName, Waiting } from "@marketplace/web-core";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { type FormEvent, type ReactNode, useState } from "react";
import { useTranslation } from "react-i18next";
import { Link, Navigate, useNavigate, useParams, useSearchParams } from "react-router";
import { type Booking, bookingErrors, holdStates, type TicketHold, useBooking, useTicketHolds } from "./api";
import { Step } from "./refunds";
import { RouteLine } from "./route-line";

type Trips = components["schemas"]["ChangeTrips"];
type Trip = components["schemas"]["ChangeTrip"];

const errors = {
  ...bookingErrors,
  TRIP_NOT_ON_SALE: "errorMoveGone",
  NOT_ENOUGH_SEATS: "errorMoveGone",
  SEAT_TAKEN: "errorMoveGone",
  PRICE_CHANGED: "errorChangePrice",
  MOVE_TOO_LATE: "errorChangeLate",
  HOLD_TOO_LATE: "errorChangeLate",
  MOVE_OFF: "errorChangeOff",
  HOLD_OFF: "errorChangeOff",
  CHANGE_NOT_POSSIBLE: "errorChangeOff",
  BOOKING_STATUS_WRONG: "errorChangeLate",
  ANSWER_MOVE_FIRST: "errorCancelMove",
  TOKEN_NOT_FOUND: "errorToken",
  TOKEN_USED: "errorTokenUsed",
  TOKEN_EXPIRED: "errorTokenOver",
} as const satisfies Record<string, MessageKey>;

type Options = NonNullable<Booking["options"]>;

/** Loads a paid seat booking before its departure. For others there is nothing to choose here. */
function WithOptions({ children }: { children: (booking: Booking, options: Options) => ReactNode }) {
  const { id = "" } = useParams();
  const { data: booking, error, isFetching, refetch } = useBooking(id);
  if (!booking) return <Waiting error={isFetching ? undefined : error} retry={refetch} />;
  if (!booking.options) return <Navigate to={`/bookings/${id}`} replace />;
  return <div className="mx-auto flex w-full max-w-2xl flex-col gap-5">{children(booking, booking.options)}</div>;
}

function useFresh() {
  const queries = useQueryClient();
  return () => Promise.all(["booking", "bookings", "tickets", "ticket-holds", "refunds", "change-trips"].map((key) => queries.invalidateQueries({ queryKey: [key] })));
}

export const ChangePage = () => <WithOptions>{(booking, options) => <Choices booking={booking} options={options} />}</WithOptions>;
export const MoveSeatsPage = () => <WithOptions>{(booking) => <MoveSeats booking={booking} />}</WithOptions>;
export const HoldPage = () => <WithOptions>{(booking, options) => <HoldTicket booking={booking} options={options} />}</WithOptions>;

/** Move, hold or cancel. */
function Choices({ booking, options }: { booking: Booking; options: Options }) {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const path = `/bookings/${booking.id}`;
  const over = (until: string) => (new Date(until) > new Date() ? t("changeOff") : t("changeEnded", { time: dayTime(until) }));
  return (
    <>
      <h1 className="text-2xl font-bold">{t("changeTitle")}</h1>
      <Card className="flex flex-col gap-4">
        <RouteLine on={booking.pickup} off={booking.dropoff} />
        <p className="text-muted">{t("bookedReference", { reference: booking.reference })}</p>
      </Card>
      <ul className="flex flex-col gap-3">
        <Choice to={options.move ? `${path}/change/trips` : undefined} title={t("changeMove")} note={options.move ? t("changeMoveHelp") : over(options.moveUntil)} />
        <Choice to={options.hold ? `${path}/hold` : undefined} title={t("changeHold")} note={options.hold ? t("changeHoldHelp") : over(options.holdUntil)} />
        {booking.cancellation && <Choice to={`${path}/cancel`} title={t("changeCancel")} note={t("changeCancelHelp", { percent: booking.cancellation.percent })} danger />}
      </ul>
      {(options.move || options.hold) && (
        <p className="rounded-xl bg-orange/10 p-4 text-orange-text">
          {options.move && t("changeMoveUntil", { time: dayTime(options.moveUntil) })} {options.hold && t("changeHoldUntil", { time: dayTime(options.holdUntil) })}
        </p>
      )}
      <Button variant="outline" asChild>
        <Link to={path}>{t("cancelKeep")}</Link>
      </Button>
    </>
  );
}

function Choice({ to, title, note, danger = false }: { to: string | undefined; title: string; note: string; danger?: boolean }) {
  const text = (
    <>
      <span className={danger ? "block text-lg font-bold text-danger" : "block text-lg font-bold"}>{title}</span>
      <span className="block text-muted">{note}</span>
    </>
  );
  return (
    <li>
      {to ? (
        <Link to={to} className="block rounded-2xl border border-line bg-surface p-5 hover:border-blue">
          {text}
        </Link>
      ) : (
        <div className="rounded-2xl border border-line p-5">{text}</div>
      )}
    </li>
  );
}

function MoveSeats({ booking }: { booking: Booking }) {
  const { t } = useTranslation();
  const navigate = useNavigate();
  const fresh = useFresh();
  const path = { path: { id: booking.id } };
  const move = useMutation({
    mutationFn: async (trip: Trip) => (await api.POST("/api/v1/bookings/{id}/change", { params: path, body: { tripId: trip.tripId, price: trip.price } })).data,
    onSuccess: (next) => next && navigate(`/bookings/${next.id}${next.status === "PENDING_PAYMENT" ? "/pay" : ""}`),
    onSettled: fresh,
  });
  return (
    <>
      <h1 className="text-2xl font-bold">{t("changeMove")}</h1>
      <PickTrip
        of={booking.id}
        load={async (date, signal) => (await api.GET("/api/v1/bookings/{id}/change/trips", { params: { ...path, query: date ? { date } : {} }, signal })).data}
        valueLabel={t("movedPaid")}
        notes={[t("changeSeats"), t("changeGone"), booking.cancellation && t("changeCap", { percent: booking.cancellation.percent })]}
        button={(trip, amount) => (trip.toPay > 0 ? t("changePay", { amount }) : t("changeDo"))}
        error={move.error}
        busy={move.isPending}
        take={(trip) => move.mutate(trip)}
      />
      <Button variant="outline" asChild>
        <Link to={`/bookings/${booking.id}`}>{t("cancelKeep")}</Link>
      </Button>
    </>
  );
}

/** Trips with enough free seats, and what the chosen one costs or gives back. */
function PickTrip({
  of,
  load,
  valueLabel,
  notes,
  button,
  error,
  busy,
  take,
}: {
  of: string;
  load: (date: string, signal: AbortSignal) => Promise<Trips | undefined>;
  valueLabel: string;
  notes: (string | undefined)[];
  button: (trip: Trip, amount: string) => string;
  error: Error | null;
  busy: boolean;
  take: (trip: Trip) => void;
}) {
  const { t } = useTranslation();
  const { dayTime, today } = useDates();
  const money = useMoney();
  const [date, setDate] = useState("");
  const [chosen, setChosen] = useState<string>();
  const trips = useQuery({
    queryKey: ["change-trips", of, date],
    queryFn: ({ signal }) => load(date, signal),
    // Others book at the same time.
    refetchInterval: 15_000,
    retry: false,
  });
  const data = trips.data;
  const trip = data?.trips.find((one) => one.tripId === chosen) ?? data?.trips[0];
  return (
    <>
      <Field label={t("changeDate")} type="date" min={today} value={date} onChange={(event) => setDate(event.target.value)} />
      {date && (
        <Button variant="outline" className="self-start" onClick={() => setDate("")}>
          {t("changeAnyDate")}
        </Button>
      )}
      {data ? (
        <>
          <h2 className="text-xl font-bold">{t("changeVans", { count: data.seats })}</h2>
          {data.trips.length === 0 && <p className="rounded-xl bg-orange/10 p-4 text-orange-text">{t("changeNone")}</p>}
          <fieldset className="flex flex-col gap-3">
            <legend className="sr-only">{t("changeVans", { count: data.seats })}</legend>
            {data.trips.map((one) => (
              <label key={one.tripId} className="flex min-h-11 cursor-pointer items-center gap-3 rounded-xl border border-line bg-surface p-4 has-checked:border-blue">
                <input type="radio" name="trip" className="size-5 shrink-0 accent-blue" checked={one === trip} onChange={() => setChosen(one.tripId)} />
                <span className="grow">
                  <span className="block font-semibold">{dayTime(one.departsAt)}</span>
                  <span className="block">{`${one.company}, ${one.vehicle}`}</span>
                  <span className="block text-muted">{t("movedFree", { count: one.freeSeats })}</span>
                </span>
                <span className="font-semibold">{money(one.seatPrice)}</span>
              </label>
            ))}
          </fieldset>
        </>
      ) : (
        <Waiting part error={trips.isFetching ? undefined : trips.error} retry={trips.refetch} />
      )}
      {data && trip && (
        <>
          <Card>
            <Facts
              rows={[
                [valueLabel, money(data.value)],
                [t("changeNewPrice", { count: data.seats }), money(trip.price)],
                trip.back > 0 ? [t("movedBack"), money(trip.back)] : [t("movedMore"), money(trip.toPay)],
              ]}
            />
          </Card>
          <ul className="flex flex-col gap-1 text-sm text-muted">
            {notes.filter(Boolean).map((note) => (
              <li key={note}>{note}</li>
            ))}
          </ul>
        </>
      )}
      <Failure error={error} own={errors} />
      {trip && (
        <Button disabled={busy} onClick={() => take(trip)}>
          {button(trip, money(trip.toPay))}
        </Button>
      )}
    </>
  );
}

function HoldTicket({ booking, options }: { booking: Booking; options: Options }) {
  const { t } = useTranslation();
  const money = useMoney();
  const navigate = useNavigate();
  const fresh = useFresh();
  const hold = useMutation({
    mutationFn: async () => (await api.POST("/api/v1/bookings/{id}/hold", { params: { path: { id: booking.id } } })).data,
    onSuccess: async (ticket) => {
      if (ticket) await navigate(`/tokens/${ticket.token}`, { replace: true });
      await fresh();
    },
    onError: fresh,
  });
  if (!options.hold) return <Navigate to={`/bookings/${booking.id}/change`} replace />;
  return (
    <>
      <h1 className="text-2xl font-bold">{t("changeHold")}</h1>
      <Card>
        <RouteLine on={booking.pickup} off={booking.dropoff} />
      </Card>
      <Card className="flex flex-col gap-4">
        <h2 className="text-xl font-bold">{t("holdWhat")}</h2>
        <ol className="flex flex-col gap-4">
          <Step done title={t("holdStep1")} note={t("holdStep1Help")} />
          <Step done={false} title={t("holdStep2")} note={t("holdStep2Help")} />
          <Step done={false} title={t("holdStep3")} note={t("holdStep3Help")} />
        </ol>
      </Card>
      <Card>
        <Facts rows={[[t("changeTokenValue"), money(booking.fare)]]} />
      </Card>
      <p className="text-sm text-muted">
        {t("holdTerms", { months: options.tokenMonths })} {booking.cancellation && t("changeCap", { percent: booking.cancellation.percent })}
      </p>
      <Failure error={hold.error} own={errors} />
      <div className="flex flex-wrap gap-3">
        <Button disabled={hold.isPending} onClick={() => hold.mutate()}>
          {t("changeHold")}
        </Button>
        <Button variant="outline" asChild>
          <Link to={`/bookings/${booking.id}`}>{t("cancelKeep")}</Link>
        </Button>
      </div>
    </>
  );
}

/** The token of one held ticket. */
export function TokenPage() {
  const { t } = useTranslation();
  const { token = "" } = useParams();
  const { dayOf } = useDates();
  const money = useMoney();
  const { name } = usePlaceName();
  const [copied, setCopied] = useState(false);
  const { data, error, isFetching, refetch } = useTicketHolds();
  if (!data) return <Waiting error={isFetching ? undefined : error} retry={refetch} />;
  const ticket = data.find((one) => one.token === token);
  if (!ticket) return <Navigate to="/my-trips" replace />;
  return (
    <div className="mx-auto flex w-full max-w-2xl flex-col gap-5">
      <div className="flex flex-col items-center gap-2 rounded-2xl bg-navy p-6 text-center text-white">
        <h1 className="text-white/80">{t("holdNumber")}</h1>
        <p className="text-3xl font-extrabold tracking-wider">{ticket.token}</p>
      </div>
      {ticket.status === "HELD" && (
        <Button variant="outline" onClick={() => navigator.clipboard.writeText(ticket.token).then(() => setCopied(true))}>
          {t(copied ? "holdCopied" : "holdCopy")}
        </Button>
      )}
      <Card>
        <Facts
          rows={[
            [t("holdStatus"), t(holdStates[ticket.status][0])],
            [t("holdUntil"), dayOf(ticket.validUntil)],
            [t("holdRoute"), `${name(ticket.from)} → ${name(ticket.to)}`],
            [t("holdSeats"), String(ticket.seats)],
            [t("holdValue"), money(ticket.value)],
          ]}
        />
      </Card>
      {ticket.status === "HELD" && <p className="text-sm text-muted">{t("holdOnce")}</p>}
      {ticket.status === "EXPIRED" && <p className="rounded-xl bg-orange/10 p-4 text-orange-text">{t("holdExpiredHelp")}</p>}
      {ticket.status === "HELD" && (
        <Button asChild>
          <Link to={`/use-token?token=${ticket.token}`}>{t("holdChoose")}</Link>
        </Button>
      )}
      {ticket.status === "EXPIRED" && (
        <Button asChild>
          <Link to={`/help?booking=${ticket.booking.id}`}>{t("helpGet")}</Link>
        </Button>
      )}
      {ticket.usedFor && (
        <Button asChild>
          <Link to={`/bookings/${ticket.usedFor.id}`}>{t("changeNewShow")}</Link>
        </Button>
      )}
      <Button variant="outline" asChild>
        <Link to="/my-trips">{t("mineTitle")}</Link>
      </Button>
    </div>
  );
}

/** Books another trip with a token. */
export function UseTokenPage() {
  const { t } = useTranslation();
  const navigate = useNavigate();
  const fresh = useFresh();
  const [params, setParams] = useSearchParams();
  const token = params.get("token") ?? "";
  const [typed, setTyped] = useState(token);
  const use = useMutation({
    mutationFn: async (trip: Trip) => (await api.POST("/api/v1/ticket-holds/{token}/use", { params: { path: { token } }, body: { tripId: trip.tripId, price: trip.price } })).data,
    onSuccess: (next) => next && navigate(`/bookings/${next.id}${next.status === "PENDING_PAYMENT" ? "/pay" : ""}`),
    onSettled: fresh,
  });
  const find = (event: FormEvent) => {
    event.preventDefault();
    setParams({ token: typed.trim().toUpperCase() }, { replace: true });
  };
  return (
    <div className="mx-auto flex w-full max-w-2xl flex-col gap-5">
      <h1 className="text-2xl font-bold">{t("holdUseTitle")}</h1>
      <form className="flex flex-col gap-3" onSubmit={find}>
        <Field label={t("holdEnter")} value={typed} onChange={(event) => setTyped(event.target.value)} placeholder="RH-XXXX-XXXX" autoCapitalize="characters" autoComplete="off" maxLength={12} />
        {typed.trim().toUpperCase() !== token && <Button type="submit">{t("holdFind")}</Button>}
      </form>
      {token && (
        <TokenTrips key={token} token={token}>
          <PickTrip
            of={token}
            load={async (date, signal) => (await api.GET("/api/v1/ticket-holds/{token}/trips", { params: { path: { token }, query: date ? { date } : {} }, signal })).data}
            valueLabel={t("changeTokenValue")}
            notes={[t("changeSeats")]}
            button={(trip, amount) => (trip.toPay > 0 ? t("changeUsePay", { amount }) : t("changeUse"))}
            error={use.error}
            busy={use.isPending}
            take={(trip) => use.mutate(trip)}
          />
        </TokenTrips>
      )}
      <Button variant="outline" asChild>
        <Link to="/my-trips">{t("mineTitle")}</Link>
      </Button>
    </div>
  );
}

/** Only a token of this account that still can be used shows its trips. */
function TokenTrips({ token, children }: { token: string; children: ReactNode }) {
  const { t } = useTranslation();
  const { data, error, isFetching, refetch } = useTicketHolds();
  if (!data) return <Waiting part error={isFetching ? undefined : error} retry={refetch} />;
  const ticket = data.find((one) => one.token === token);
  if (ticket?.status === "HELD") return children;
  return (
    <p role="alert" className="font-medium text-danger">
      {t(!ticket ? "errorToken" : ticket.status === "EXPIRED" ? "errorTokenOver" : "errorTokenUsed")}
    </p>
  );
}

/** Held tickets under "My trips". Those that were used are seen in their bookings. */
export function HeldTickets() {
  const { t } = useTranslation();
  const { data = [] } = useTicketHolds();
  const open = data.filter((ticket) => ticket.status === "HELD" || ticket.status === "EXPIRED");
  return (
    <>
      {open.length > 0 && (
        <section className="flex flex-col gap-3">
          <h2 className="text-xl font-bold">{t("holdMine")}</h2>
          <ul className="flex flex-col gap-3">
            {open.map((ticket) => (
              <HeldTicket key={ticket.token} ticket={ticket} />
            ))}
          </ul>
        </section>
      )}
      <Link to="/use-token" className="inline-flex min-h-11 items-center self-start font-semibold text-blue-dark underline">
        {t("holdUseLink")}
      </Link>
    </>
  );
}

function HeldTicket({ ticket }: { ticket: TicketHold }) {
  const { t } = useTranslation();
  const { dayOf } = useDates();
  const money = useMoney();
  const { name } = usePlaceName();
  const [text, tone] = holdStates[ticket.status];
  return (
    <li>
      <Card className="flex flex-col items-start gap-3 p-5">
        <div className="flex w-full flex-wrap items-center justify-between gap-2">
          <span className="font-semibold">{ticket.token}</span>
          <Pill tone={tone}>{t(text)}</Pill>
        </div>
        <p>{`${name(ticket.from)} → ${name(ticket.to)}, ${money(ticket.value)}`}</p>
        <p className="text-muted">{`${t("holdUntil")}: ${dayOf(ticket.validUntil)}`}</p>
        <Button asChild>
          <Link to={`/tokens/${ticket.token}`}>{t("holdShow")}</Link>
        </Button>
      </Card>
    </li>
  );
}
