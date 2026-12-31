import { Button, Card, cn, Pill } from "@marketplace/design-system";
import { api, Failure, Field, useDates, usePlaceName, useSessionStatus, Waiting } from "@marketplace/web-core";
import { useMutation } from "@tanstack/react-query";
import { useState } from "react";
import { useTranslation } from "react-i18next";
import { Link, useNavigate, useParams, useSearchParams } from "react-router";
import { useBookings } from "../api";
import { errors, states, topicName, topics, useKeep, useTicket, useTickets } from "./api";
import { Emergency } from "./emergency";

const area = "min-h-32 w-full rounded-xl border border-line bg-surface p-3";

/** The numbers for an emergency are here also for a visitor who is not logged in. */
export function HelpPage() {
  const { t } = useTranslation();
  const [query] = useSearchParams();
  const booking = query.get("booking") ?? undefined;
  const session = useSessionStatus();
  return (
    <div className="mx-auto flex w-full max-w-2xl flex-col gap-6">
      <h1 className="text-2xl font-bold">{t("helpTitle")}</h1>
      <Emergency about={booking ? { bookingId: booking } : {}} />
      {session === "out" && (
        <Button asChild>
          <Link to="/login" state={{ next: `/help?${query}` }}>
            {t("signInOrRegister")}
          </Link>
        </Button>
      )}
      {session === "in" && (
        <>
          <section className="flex flex-col gap-3">
            <h2 className="text-xl font-bold">{t("helpAbout")}</h2>
            <ul className="overflow-hidden rounded-2xl border border-line bg-surface">
              {Object.entries(topics).map(([topic, name]) => (
                <li key={topic} className="border-b border-line last:border-0">
                  <Link to={`/help/new?${new URLSearchParams({ topic, ...(booking && { booking }) })}`} className="flex min-h-14 items-center px-4 font-semibold hover:bg-canvas">
                    {t(name)}
                  </Link>
                </li>
              ))}
            </ul>
          </section>
          <Yours />
        </>
      )}
    </div>
  );
}

function Yours() {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const { data, error, refetch } = useTickets();
  if (!data) return <Waiting part error={error} retry={refetch} />;
  if (data.length === 0) return null;
  return (
    <section className="flex flex-col gap-3">
      <h2 className="text-xl font-bold">{t("helpYours")}</h2>
      <ul className="flex flex-col gap-3">
        {data.map((ticket) => {
          const [state, tone] = states[ticket.status];
          return (
            <li key={ticket.id}>
              <Link to={`/help/${ticket.id}`} className="flex flex-col gap-2 rounded-2xl border border-line bg-surface p-4 hover:bg-canvas">
                <span className="flex flex-wrap items-center justify-between gap-2">
                  <span className="font-semibold">{t(topicName(ticket.topic))}</span>
                  <Pill tone={tone}>{t(state)}</Pill>
                </span>
                <span className="line-clamp-2 break-words text-muted">{ticket.messages.at(-1)?.text}</span>
                <span className="text-sm text-muted">
                  {ticket.reference}, {dayTime(ticket.createdAt)}
                </span>
              </Link>
            </li>
          );
        })}
      </ul>
    </section>
  );
}

export function AskHelpPage() {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const { name: placeName } = usePlaceName();
  const navigate = useNavigate();
  const [query] = useSearchParams();
  const wanted = query.get("topic") ?? "";
  const [topic, setTopic] = useState<keyof typeof topics>(wanted in topics ? (wanted as keyof typeof topics) : "OTHER");
  const [booking, setBooking] = useState(query.get("booking") ?? "");
  const [text, setText] = useState("");
  const bookings = useBookings();
  const keep = useKeep();
  const send = useMutation({
    mutationFn: () => api.POST("/api/v1/help", { body: { topic, text: text.trim(), ...(booking && { bookingId: booking }) } }),
    onSuccess: async (answer) => {
      await keep(answer);
      if (answer.data) void navigate(`/help/${answer.data.id}`, { replace: true });
    },
  });
  return (
    <form
      className="mx-auto flex w-full max-w-2xl flex-col gap-5"
      onSubmit={(event) => {
        event.preventDefault();
        send.mutate();
      }}
    >
      <h1 className="text-2xl font-bold">{t("helpWrite")}</h1>
      <Field label={t("helpAbout")}>
        {(props) => (
          <select {...props} value={topic} onChange={(event) => setTopic(event.target.value as keyof typeof topics)}>
            {Object.entries(topics).map(([value, name]) => (
              <option key={value} value={value}>
                {t(name)}
              </option>
            ))}
          </select>
        )}
      </Field>
      <Field label={t("helpWhichTrip")}>
        {(props) => (
          <select {...props} value={booking} onChange={(event) => setBooking(event.target.value)}>
            <option value="">{t("helpNoTrip")}</option>
            {bookings.data?.map((one) => (
              <option key={one.id} value={one.id}>
                {`${one.reference}, ${placeName(one.from)} – ${placeName(one.to)}, ${dayTime(one.departsAt)}`}
              </option>
            ))}
          </select>
        )}
      </Field>
      <Field label={t("helpText")}>{(props) => <textarea {...props} className={area} maxLength={2000} value={text} onChange={(event) => setText(event.target.value)} />}</Field>
      <Failure error={send.error} own={errors} />
      <Button type="submit" disabled={!text.trim() || send.isPending}>
        {t("helpSend")}
      </Button>
    </form>
  );
}

export function HelpTicketPage() {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const { id = "" } = useParams();
  const { data: ticket, error, refetch } = useTicket(id);
  const [text, setText] = useState("");
  const keep = useKeep();
  const send = useMutation({
    mutationFn: () => api.POST("/api/v1/help/{id}/messages", { params: { path: { id } }, body: { text: text.trim() } }),
    onSuccess: async (answer) => {
      setText("");
      await keep(answer);
    },
  });
  if (!ticket) return <Waiting error={error} retry={refetch} own={errors} />;
  const [state, tone] = states[ticket.status];
  return (
    <div className="mx-auto flex w-full max-w-2xl flex-col gap-5">
      <div className="flex flex-wrap items-center justify-between gap-2">
        <h1 className="text-2xl font-bold">{t(topicName(ticket.topic))}</h1>
        <Pill tone={tone}>{t(state)}</Pill>
      </div>
      <p className="text-muted">{ticket.reference}</p>
      {ticket.bookingId && (
        <Link to={`/bookings/${ticket.bookingId}`} className="inline-flex min-h-11 items-center self-start font-semibold text-blue-dark underline">
          {t("topicBooking")}
        </Link>
      )}
      {ticket.carBookingId && ticket.side === "PASSENGER" && (
        <Link to={`/car-bookings/${ticket.carBookingId}`} className="inline-flex min-h-11 items-center self-start font-semibold text-blue-dark underline">
          {t("topicBooking")}
        </Link>
      )}
      {ticket.topic === "EMERGENCY" && ticket.status !== "CLOSED" && <p className="font-semibold">{t("helpAlerted")}</p>}
      <ol className="flex flex-col gap-3">
        {ticket.messages.map((message) => (
          <li key={message.at} className={cn("flex max-w-[85%] flex-col gap-1 rounded-2xl p-4", message.staff ? "self-start border border-line bg-surface" : "self-end bg-blue/10")}>
            <span className="text-sm text-muted">{`${t(message.staff ? "helpTeam" : "helpYou")}, ${dayTime(message.at)}`}</span>
            <span className="whitespace-pre-wrap break-words">{message.text}</span>
          </li>
        ))}
      </ol>
      {ticket.status === "CLOSED" ? (
        <Card className="flex flex-col items-start gap-3">
          <p>{t("helpClosedHelp")}</p>
          <Button asChild variant="outline">
            <Link to="/help">{t("helpTitle")}</Link>
          </Button>
        </Card>
      ) : (
        <form
          className="flex flex-col gap-3"
          onSubmit={(event) => {
            event.preventDefault();
            send.mutate();
          }}
        >
          <Field label={t("helpAnswer")}>{(props) => <textarea {...props} className={area} maxLength={2000} value={text} onChange={(event) => setText(event.target.value)} />}</Field>
          <Failure error={send.error} own={errors} />
          <Button type="submit" disabled={!text.trim() || send.isPending} className="self-start">
            {t("helpSend")}
          </Button>
        </form>
      )}
    </div>
  );
}
