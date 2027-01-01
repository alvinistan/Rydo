import { Button, Card, Panel } from "@marketplace/design-system";
import { parseMobileNumber } from "@marketplace/shared-types";
import { api, Failure, Field, Waiting } from "@marketplace/web-core";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { useState } from "react";
import { useTranslation } from "react-i18next";
import { Link, useNavigate, useParams } from "react-router";
import { reports, useKeep } from "../help/api";
import { Emergency } from "../help/emergency";
import { Tick } from "./ride-form";

const link = "inline-flex min-h-11 items-center self-start font-semibold text-blue-dark underline";

/** For a passenger with a booking, and for the owner with a trip. */
export function SafetyPage({ side }: { side: "passenger" | "owner" }) {
  const { t } = useTranslation();
  const { id = "" } = useParams();
  return (
    <div className="mx-auto flex w-full max-w-2xl flex-col gap-5">
      <h1 className="text-2xl font-bold">{t("safeTitle")}</h1>
      <Emergency about={side === "owner" ? { carTripId: id } : { carBookingId: id }} />
      <Contact />
      {side === "passenger" && (
        <>
          <Button variant="outline" asChild>
            <Link to={`/car-bookings/${id}/track`}>{t("safeShare")}</Link>
          </Button>
          <Link to={`/car-bookings/${id}/report`} className={link}>
            {t("safeReport")}
          </Link>
        </>
      )}
      <Blocked />
      <Link to={side === "owner" ? `/share-your-car/trips/${id}` : `/car-bookings/${id}`} className={link}>
        {t(side === "owner" ? "tripDetailsTitle" : "mineDetails")}
      </Link>
    </div>
  );
}

function Contact() {
  const { t } = useTranslation();
  const queries = useQueryClient();
  const { data, error, refetch } = useQuery({
    queryKey: ["emergency-contact"],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/car-sharing/emergency-contact", { signal })).data,
  });
  const [typed, setTyped] = useState<string>();
  const text = typed ?? data?.phone?.replace("+94", "") ?? "";
  const phone = parseMobileNumber(text);
  const save = useMutation({
    mutationFn: () => api.PUT("/api/v1/car-sharing/emergency-contact", { body: { phone: phone ?? "" } }),
    onSuccess: () => {
      setTyped(undefined);
      return queries.invalidateQueries({ queryKey: ["emergency-contact"] });
    },
  });
  return (
    <Panel title={t("shareEmergency")}>
      <p className="text-muted">{t("safeContactHelp")}</p>
      {data ? (
        <form
          className="flex flex-col gap-3"
          onSubmit={(event) => {
            event.preventDefault();
            save.mutate();
          }}
        >
          {!data.phone && <p>{t("safeContactNone")}</p>}
          <Field label={t("phoneNumber")}>
            {(props) => (
              <input
                {...props}
                type="tel"
                value={text}
                onChange={(event) => {
                  save.reset();
                  setTyped(event.target.value);
                }}
              />
            )}
          </Field>
          <Failure error={save.error} />
          <div className="flex flex-wrap items-center gap-3">
            <Button type="submit" variant="outline" disabled={!phone || phone === data.phone || save.isPending}>
              {t("save")}
            </Button>
            <span role="status">{save.isSuccess && t("safeContactSaved")}</span>
          </div>
        </form>
      ) : (
        <Waiting part error={error} retry={refetch} />
      )}
    </Panel>
  );
}

function Blocked() {
  const { t } = useTranslation();
  const queries = useQueryClient();
  const { data } = useQuery({ queryKey: ["blocks"], queryFn: async ({ signal }) => (await api.GET("/api/v1/car-sharing/blocks", { signal })).data });
  const allow = useMutation({
    mutationFn: (personId: string) => api.DELETE("/api/v1/car-sharing/blocks/{personId}", { params: { path: { personId } } }),
    onSuccess: () => queries.invalidateQueries({ queryKey: ["blocks"] }),
  });
  if (!data?.length) return null;
  return (
    <Panel title={t("safeBlocked")}>
      <Failure error={allow.error} />
      <ul className="flex flex-col">
        {data.map((person) => (
          <li key={person.id} className="flex flex-wrap items-center justify-between gap-3 py-1">
            <span className="font-semibold">{person.name || t("rideSomebody")}</span>
            <Button variant="outline" aria-label={`${t("safeAllow")}, ${person.name || t("rideSomebody")}`} disabled={allow.isPending} onClick={() => allow.mutate(person.id)}>
              {t("safeAllow")}
            </Button>
          </li>
        ))}
      </ul>
    </Panel>
  );
}

type Topic = keyof typeof reports;

/** About the other person of a booking. An owner can only choose what fits a passenger. */
export function ReportPage({ side }: { side: "passenger" | "owner" }) {
  const { t } = useTranslation();
  const { id = "", trip = "" } = useParams();
  const navigate = useNavigate();
  const queries = useQueryClient();
  const keep = useKeep();
  const topics = (Object.keys(reports) as Topic[]).filter((topic) => side === "passenger" || topic === "RUDE" || topic === "OTHER");
  const [topic, setTopic] = useState<Topic>();
  const [text, setText] = useState("");
  const [block, setBlock] = useState(true);
  const blockPerson = async () => {
    await api.POST("/api/v1/car-sharing/bookings/{id}/block", { params: { path: { id } } });
    await queries.invalidateQueries({ queryKey: ["blocks"] });
  };
  const send = useMutation({
    mutationFn: async (chosen: Topic) => {
      // First, because it can be done twice without harm and a report cannot.
      if (block) await blockPerson();
      return api.POST("/api/v1/help", { body: { topic: chosen, carBookingId: id, ...(text.trim() && { text: text.trim() }) } });
    },
    onSuccess: async (answer) => {
      await keep(answer);
      if (answer.data) void navigate(`/help/${answer.data.id}`, { replace: true });
    },
  });
  const only = useMutation({
    mutationFn: blockPerson,
    onSuccess: () => navigate(side === "owner" ? `/share-your-car/trips/${trip}/safety` : `/car-bookings/${id}/safety`, { replace: true }),
  });
  const busy = send.isPending || only.isPending;
  return (
    <form
      className="mx-auto flex w-full max-w-2xl flex-col gap-5"
      onSubmit={(event) => {
        event.preventDefault();
        if (topic) send.mutate(topic);
      }}
    >
      <h1 className="text-2xl font-bold">{t("safeReport")}</h1>
      <fieldset className="flex flex-col gap-1">
        <legend className="mb-2 font-semibold">{t("helpText")}</legend>
        {topics.map((one) => (
          <label key={one} className="flex min-h-11 items-center gap-3">
            <input type="radio" name="topic" className="size-5" checked={topic === one} onChange={() => setTopic(one)} />
            {t(reports[one])}
          </label>
        ))}
      </fieldset>
      <Field label={t("helpMore")}>
        {(props) => (
          <textarea {...props} className="min-h-28 w-full rounded-xl border border-line bg-surface p-3" maxLength={2000} value={text} onChange={(event) => setText(event.target.value)} />
        )}
      </Field>
      <Card className="flex flex-col gap-1">
        <Tick label={t("safeBlock")} on={block} onChange={setBlock} />
        <p className="text-sm text-muted">{t("safeBlockPaid")}</p>
      </Card>
      <p className="text-muted">
        {t("safeTeam")} {t("safeSecret")}
      </p>
      <Failure error={send.error ?? only.error} />
      <Button type="submit" disabled={busy || !topic || (topic === "OTHER" && !text.trim())}>
        {t("safeSend")}
      </Button>
      <Button variant="outline" disabled={busy} onClick={() => only.mutate()}>
        {t("safeOnlyBlock")}
      </Button>
    </form>
  );
}
