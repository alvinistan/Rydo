import { Button, Card, cn, Facts, Panel } from "@marketplace/design-system";
import { api, Failure, Field, useDates, usePlaceName, Waiting } from "@marketplace/web-core";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { useState } from "react";
import { useTranslation } from "react-i18next";
import { useParams } from "react-router";

const errors = { HELP_NOT_FOUND: "notFoundTitle", HELP_CLOSED: "askedClosed" } as const;

/** What our team asked the company about a complaint. A notification leads here. */
export function AskedPage() {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const { name } = usePlaceName();
  const { id = "" } = useParams();
  const path = { params: { path: { id } } };
  const queries = useQueryClient();
  const [text, setText] = useState("");
  const asked = useQuery({
    queryKey: ["asked", id],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/owner/help/{id}", { ...path, signal })).data,
    refetchInterval: 15_000,
    retry: false,
  });
  const send = useMutation({
    mutationFn: () => api.POST("/api/v1/owner/help/{id}/messages", { ...path, body: { text: text.trim() } }),
    onSuccess: ({ data }) => {
      queries.setQueryData(["asked", id], data);
      setText("");
    },
  });
  const one = asked.data;
  if (!one) return <Waiting error={asked.error} retry={asked.refetch} own={errors} />;
  return (
    <div className="flex max-w-3xl flex-col gap-5">
      <h1 className="text-2xl font-bold">{t("askedTitle")}</h1>
      <Panel title={`${name(one.from)} – ${name(one.to)}`}>
        <Facts
          rows={[
            [t("tripLeaves"), dayTime(one.departsAt)],
            [t("ownVan"), one.registrationNumber],
            [t("askedBooking"), one.bookingReference],
          ]}
        />
      </Panel>
      <ol className="flex flex-col gap-3">
        {one.messages.map((message) => (
          <li key={message.at} className={cn("flex flex-col gap-1 rounded-2xl border border-line p-4", message.staff ? "bg-blue/5" : "bg-surface")}>
            <span className="text-sm text-muted">{`${t(message.staff ? "askedTeam" : "askedYou")} · ${dayTime(message.at)}`}</span>
            <span className="whitespace-pre-wrap break-words">{message.text}</span>
          </li>
        ))}
      </ol>
      {one.status === "CLOSED" ? (
        <p className="text-muted">{t("askedClosed")}</p>
      ) : (
        <Card>
          <form
            className="flex flex-col gap-3"
            onSubmit={(event) => {
              event.preventDefault();
              send.mutate();
            }}
          >
            <Field label={t("askedReply")}>
              {(props) => <textarea {...props} className="min-h-28 w-full rounded-xl border border-line bg-surface p-3" maxLength={2000} value={text} onChange={(event) => setText(event.target.value)} />}
            </Field>
            <p className="text-sm text-muted">{t("askedHelp")}</p>
            <Failure error={send.error} own={errors} />
            <Button type="submit" className="self-start" disabled={!text.trim() || send.isPending}>
              {t("helpSend")}
            </Button>
          </form>
        </Card>
      )}
    </div>
  );
}
