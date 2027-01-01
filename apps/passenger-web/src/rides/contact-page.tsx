import { Button, Card, cn } from "@marketplace/design-system";
import { api, Failure, Field, useDates, Waiting } from "@marketplace/web-core";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { useState } from "react";
import { useTranslation } from "react-i18next";
import { Link, useParams } from "react-router";
import { rideErrors } from "./rides";

const errors = { ...rideErrors, MESSAGES_CLOSED: "errorMsgClosed", TOO_MANY_MESSAGES: "errorMsgMany" } as const;

/** The passenger and the owner of a paid booking call or write to each other, until the trip is over. */
export function ContactPage({ side }: { side: "passenger" | "owner" }) {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const { id = "" } = useParams();
  const queries = useQueryClient();
  const [text, setText] = useState("");
  const path = { params: { path: { id } } };
  const queryKey = ["car-messages", id];
  const { data, error, refetch } = useQuery({
    queryKey,
    queryFn: async ({ signal }) => (await api.GET("/api/v1/car-sharing/bookings/{id}/messages", { ...path, signal })).data ?? null,
    refetchInterval: (query) => (query.state.data?.open ? 5_000 : false),
    retry: false,
  });
  const send = useMutation({
    mutationFn: () => api.POST("/api/v1/car-sharing/bookings/{id}/messages", { ...path, body: { text: text.trim() } }),
    onSuccess: async (answer) => {
      setText("");
      // An older answer that is still on its way must not hide the new message.
      await queries.cancelQueries({ queryKey });
      queries.setQueryData(queryKey, answer.data);
    },
    onError: () => refetch(),
  });
  if (!data) return <Waiting error={error} retry={refetch} own={errors} />;
  return (
    <div className="mx-auto flex w-full max-w-2xl flex-col gap-5">
      <h1 className="text-2xl font-bold">{t(side === "owner" ? "msgPassenger" : "msgOwner")}</h1>
      <Card className="flex flex-col gap-2">
        <span className="text-lg font-semibold">{data.name ?? t("ticketPassenger")}</span>
        <span className="text-muted">{data.booking}</span>
        {data.phone && (
          <Button asChild className="self-start">
            <a href={`tel:${data.phone}`}>{t("msgCall", { phone: data.phone })}</a>
          </Button>
        )}
        <p className="text-sm text-muted">{t("msgHelp")}</p>
      </Card>
      {data.messages.length === 0 ? (
        <p className="text-muted">{t("msgNone")}</p>
      ) : (
        <ol className="flex flex-col gap-3" aria-live="polite">
          {data.messages.map((message) => (
            <li key={message.id} className={cn("flex max-w-[85%] flex-col gap-1 rounded-2xl p-4", message.mine ? "self-end bg-blue/10" : "self-start border border-line bg-surface")}>
              <span className="text-sm text-muted">{`${message.mine ? t("helpYou") : (data.name ?? t("ticketPassenger"))}, ${dayTime(message.at)}`}</span>
              <span className="whitespace-pre-wrap break-words">{message.text}</span>
            </li>
          ))}
        </ol>
      )}
      <Failure error={send.error} own={errors} />
      {data.open ? (
        <form
          className="flex flex-col gap-3"
          onSubmit={(event) => {
            event.preventDefault();
            send.mutate();
          }}
        >
          <Field label={t("msgText")}>
            {(props) => (
              <textarea {...props} className="min-h-20 w-full rounded-xl border border-line bg-surface p-3" maxLength={500} value={text} onChange={(event) => setText(event.target.value)} />
            )}
          </Field>
          <Button type="submit" className="self-start" disabled={!text.trim() || send.isPending}>
            {t("helpSend")}
          </Button>
        </form>
      ) : (
        !send.error && <p>{t("errorMsgClosed")}</p>
      )}
      <Link to={side === "owner" ? `/share-your-car/trips/${data.tripId}` : `/car-bookings/${id}`} className="inline-flex min-h-11 items-center self-start font-semibold text-blue-dark underline">
        {t(side === "owner" ? "tripDetailsTitle" : "mineDetails")}
      </Link>
    </div>
  );
}
