import { Button, Card, cn, Facts, Panel, Pill } from "@marketplace/design-system";
import { api, Failure, Field, useDates, useMoney, usePlaceName, Waiting } from "@marketplace/web-core";
import { useMutation } from "@tanstack/react-query";
import { useState } from "react";
import { useTranslation } from "react-i18next";
import { Link, useParams } from "react-router";
import { bookingPath } from "../booking-path";
import { AlarmSettings } from "./alarm";
import { blocked, errors, type HelpCase, type HelpCaseRow, sides, states, topics, useCase, useCaseChange, useCases, WAITING } from "./api";

const ALL: HelpCase["status"][] = [...WAITING, "CLOSED"];

/** On the dashboard: emergencies that somebody takes care of. The others ring above every page. */
export function EmergencyBanner() {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const { data } = useCases(WAITING);
  return (
    <ul className="flex flex-col gap-3 empty:hidden">
      {data
        ?.filter((one) => one.topic === "EMERGENCY" && one.takenAt)
        .map((one) => (
          <li key={one.id}>
            <Link to={`/help/${one.id}`} className="flex min-h-14 flex-col rounded-2xl border-2 border-danger bg-surface p-4">
              <span className="text-lg font-bold text-danger">{t("caseNow")}</span>
              <span>{[one.name, dayTime(one.updatedAt)].filter(Boolean).join(", ")}</span>
              <span className="font-semibold">{t("alarmTaken", { name: one.takenBy ?? t("manageNoName") })}</span>
            </Link>
          </li>
        ))}
    </ul>
  );
}

export function HelpCasesPage() {
  const { t } = useTranslation();
  const [all, setAll] = useState(false);
  const { data, error, refetch } = useCases(all ? ALL : WAITING);
  if (!data) return <Waiting error={error} retry={refetch} own={errors} />;
  return (
    <div className="flex max-w-5xl flex-col gap-5">
      <h1 className="text-2xl font-bold">{t("adminHelp")}</h1>
      <label className="flex min-h-11 items-center gap-3">
        <input type="checkbox" className="size-5" checked={all} onChange={(event) => setAll(event.target.checked)} />
        {t("caseAll")}
      </label>
      {data.length === 0 ? (
        <p className="text-muted">{t("caseNone")}</p>
      ) : (
        <ul className="flex flex-col gap-3">
          {data.map((one) => (
            <li key={one.id}>
              <CaseLink one={one} />
            </li>
          ))}
        </ul>
      )}
      <AlarmSettings />
    </div>
  );
}

export function CaseLink({ one }: { one: HelpCaseRow }) {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const [state, tone] = states[one.status];
  const urgent = one.topic === "EMERGENCY" && one.status !== "CLOSED";
  return (
    <Link to={`/help/${one.id}`} className={cn("flex flex-col gap-2 rounded-2xl border bg-surface p-4 hover:bg-canvas", urgent ? "border-2 border-danger" : "border-line")}>
      <span className="flex flex-wrap items-center justify-between gap-2">
        <span className={cn("font-semibold", urgent && "text-danger")}>{t(topics[one.topic])}</span>
        <Pill tone={urgent ? "bad" : tone}>{t(state)}</Pill>
      </span>
      {one.text && <span className="line-clamp-2 break-words">{one.text}</span>}
      <span className="text-sm text-muted">{[one.carSharing && t("caseShared"), t(sides[one.side]), one.name, one.reference, dayTime(one.updatedAt)].filter(Boolean).join(" · ")}</span>
    </Link>
  );
}

export function HelpCasePage() {
  const { t } = useTranslation();
  const { id = "" } = useParams();
  const { data: one, error, refetch } = useCase(id);
  if (!one) return <Waiting error={error} retry={refetch} own={errors} />;
  const [state, tone] = states[one.status];
  const urgent = one.topic === "EMERGENCY" && one.status !== "CLOSED";
  return (
    <div className="flex max-w-5xl flex-col gap-5">
      <div className="flex flex-wrap items-center justify-between gap-2">
        <h1 className={cn("text-2xl font-bold", urgent && "text-danger")}>{t(topics[one.topic])}</h1>
        <Pill tone={urgent ? "bad" : tone}>{t(state)}</Pill>
      </div>
      {one.takenAt && <p className="font-semibold">{t("alarmTaken", { name: one.takenBy ?? t("manageNoName") })}</p>}
      <div className="grid items-start gap-5 lg:grid-cols-[3fr_2fr]">
        <div className="flex min-w-0 flex-col gap-5">
          <Conversation one={one} />
          {one.status !== "CLOSED" && <Answer id={id} booking={one.complaint !== undefined && !one.carSharing} />}
        </div>
        <div className="flex min-w-0 flex-col gap-5">
          <Who one={one} />
          {one.about && <About about={one.about} />}
          {urgent && one.trip && <VanPlace id={id} car={one.carSharing} />}
          {one.complaint && <Decide key={one.complaint.left} id={id} closed={one.status === "CLOSED"} car={one.carSharing} complaint={one.complaint} />}
          {one.status !== "CLOSED" && <Close id={id} />}
        </div>
      </div>
    </div>
  );
}

function Conversation({ one }: { one: HelpCase }) {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  if (one.messages.length === 0) return null;
  return (
    <ol className="flex flex-col gap-3">
      {one.messages.map((message) => (
        <li key={message.at} className={cn("flex flex-col gap-1 rounded-2xl border border-line p-4", message.internal ? "bg-orange/10" : message.staff ? "bg-blue/5" : "bg-surface")}>
          <span className="text-sm text-muted">
            {[
              message.author || t(message.staff ? "helpTeam" : sides[one.side]),
              message.company && !message.staff && one.trip?.company,
              dayTime(message.at),
              message.internal && t("caseNote"),
              message.company && message.staff && t("caseBoth"),
            ]
              .filter(Boolean)
              .join(" · ")}
          </span>
          <span className="whitespace-pre-wrap break-words">{message.text}</span>
        </li>
      ))}
    </ol>
  );
}

function Who({ one }: { one: HelpCase }) {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const { name } = usePlaceName();
  const { trip } = one;
  return (
    <Panel title={t(sides[one.side])}>
      <p className="font-semibold">{one.name}</p>
      {one.phone && (
        <Button asChild>
          <a href={`tel:${one.phone}`}>{t("caseCall", { name: one.phone })}</a>
        </Button>
      )}
      {one.carSharing && <p>{t("caseShared")}</p>}
      {one.bookingReference && (
        <Link to={bookingPath(one.bookingReference)} className="inline-flex min-h-11 items-center self-start font-semibold text-blue-dark underline">
          {one.bookingReference}
        </Link>
      )}
      {trip && (
        <>
          <Facts
            rows={[
              [t("caseTrip"), `${name(trip.from)} – ${name(trip.to)}, ${dayTime(trip.departsAt)}`],
              [t("adminVehicles"), `${trip.vehicle}, ${trip.registrationNumber}`],
              [t("caseDriver"), trip.driver],
              [t(one.carSharing ? "caseOwner" : "adminCompanies"), trip.company],
            ]}
          />
          {trip.companyPhone && (
            <Button asChild variant="outline">
              <a href={`tel:${trip.companyPhone}`}>{`${t(one.carSharing ? "caseCallOwner" : "caseCallCompany")}, ${trip.companyPhone}`}</a>
            </Button>
          )}
        </>
      )}
    </Panel>
  );
}

/** The person that a report is about. */
function About({ about }: { about: NonNullable<HelpCase["about"]> }) {
  const { t } = useTranslation();
  return (
    <Panel title={t("caseAbout")}>
      <p className="font-semibold">{about.name}</p>
      <Facts rows={[[t("caseReports"), String(about.reports)]]} />
      {about.phone && (
        <Button asChild variant="outline">
          <a href={`tel:${about.phone}`}>{`${t("caseCallAbout")}, ${about.phone}`}</a>
        </Button>
      )}
      {about.carOwnerId && (
        <Link to={`/car-owners/${about.carOwnerId}`} className="inline-flex min-h-11 items-center self-start font-semibold text-blue-dark underline">
          {t("caseSuspend")}
        </Link>
      )}
    </Panel>
  );
}

function VanPlace({ id, car }: { id: string; car: boolean }) {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const look = useMutation({ mutationFn: () => api.POST("/api/v1/admin/help/{id}/van-place", { params: { path: { id } } }) });
  const place = look.data?.data;
  return (
    <Card className="flex flex-col items-start gap-3">
      <Button variant="outline" disabled={look.isPending} onClick={() => look.mutate()}>
        {t(car ? "caseCarPlace" : "casePlace")}
      </Button>
      <p className="text-sm text-muted">{t("casePlaceHelp")}</p>
      <Failure error={look.error} own={errors} />
      {place &&
        (place.at ? (
          <a
            href={`https://www.google.com/maps/search/?api=1&query=${place.latitude},${place.longitude}`}
            target="_blank"
            rel="noreferrer"
            className="inline-flex min-h-11 items-center font-semibold text-blue-dark underline"
          >
            {`${t("casePlaceAt", { time: dayTime(place.at) })}: ${place.latitude?.toFixed(5)}, ${place.longitude?.toFixed(5)}`}
          </a>
        ) : (
          <p>{t(car ? "caseCarPlaceNone" : "casePlaceNone")}</p>
        ))}
    </Card>
  );
}

const area = "min-h-28 w-full rounded-xl border border-line bg-surface p-3";

function Answer({ id, booking }: { id: string; /** Only then there is a company to ask. */ booking: boolean }) {
  const { t } = useTranslation();
  const [text, setText] = useState("");
  const [internal, setInternal] = useState(false);
  const [both, setBoth] = useState(false);
  const to = internal ? "TEAM" : both ? "BOTH" : "PERSON";
  const send = useCaseChange(id, () => api.POST("/api/v1/admin/help/{id}/messages", { params: { path: { id } }, body: { text: text.trim(), to } }));
  return (
    <Card>
      <form
        className="flex flex-col gap-3"
        onSubmit={(event) => {
          event.preventDefault();
          send.mutate(undefined, { onSuccess: () => setText("") });
        }}
      >
        <Field label={t("caseReply")}>{(props) => <textarea {...props} className={area} maxLength={2000} value={text} onChange={(event) => setText(event.target.value)} />}</Field>
        <label className="flex min-h-11 items-center gap-3">
          <input type="checkbox" className="size-5" checked={internal} onChange={(event) => setInternal(event.target.checked)} />
          {t("caseNote")}
        </label>
        {booking && !internal && (
          <label className="flex min-h-11 items-center gap-3">
            <input type="checkbox" className="size-5" checked={both} onChange={(event) => setBoth(event.target.checked)} />
            {t("caseCompanyToo")}
          </label>
        )}
        <Failure error={send.error} own={errors} />
        <Button type="submit" className="self-start" disabled={!text.trim() || send.isPending}>
          {t(internal ? "caseSaveNote" : "helpSend")}
        </Button>
      </form>
    </Card>
  );
}

type Payer = NonNullable<NonNullable<HelpCase["complaint"]>["payer"]>;

/** What goes back to the passenger, and who pays for it. */
function Decide({ id, closed, car, complaint }: { id: string; closed: boolean; car: boolean; complaint: NonNullable<HelpCase["complaint"]> }) {
  const { t } = useTranslation();
  const money = useMoney();
  const [amount, setAmount] = useState(String(complaint.left));
  const [payer, setPayer] = useState<Payer>("COMPANY");
  const refund = useCaseChange(id, () => api.POST("/api/v1/admin/help/{id}/refund", { params: { path: { id } }, body: { amount: Number(amount), payer } }));
  if (complaint.decided !== undefined) {
    return (
      <Panel title={t("caseDecide")}>
        <p className="font-semibold">{t("caseDecided", { amount: money(complaint.decided), payer: t(complaint.payer === "PLATFORM" ? "caseByPlatform" : car ? "caseByOwner" : "caseByCompany") })}</p>
      </Panel>
    );
  }
  if (closed) return null;
  const reason = blocked[complaint.state];
  if (reason) {
    return (
      <Panel title={t("caseDecide")}>
        <p>{t(reason)}</p>
      </Panel>
    );
  }
  return (
    <Panel title={t("caseDecide")}>
      <form
        className="flex flex-col gap-3"
        onSubmit={(event) => {
          event.preventDefault();
          refund.mutate(undefined);
        }}
      >
        <p>{t("caseLeft", { paid: money(complaint.paid), left: money(complaint.left) })}</p>
        <Field label={t("caseAmount")} type="number" inputMode="decimal" required min={1} max={complaint.left} step="0.01" value={amount} onChange={(event) => setAmount(event.target.value)} />
        <Field label={t("casePayer")}>
          {(props) => (
            <select {...props} value={payer} onChange={(event) => setPayer(event.target.value as Payer)}>
              <option value="COMPANY">{t(car ? "casePayOwner" : "casePayCompany")}</option>
              <option value="PLATFORM">{t("casePayPlatform")}</option>
            </select>
          )}
        </Field>
        <Failure error={refund.error} own={errors} />
        <Button type="submit" className="self-start" disabled={refund.isPending}>
          {t("caseRefund")}
        </Button>
        <p className="text-sm text-muted">{t("caseRefundHelp")}</p>
      </form>
    </Panel>
  );
}

function Close({ id }: { id: string }) {
  const { t } = useTranslation();
  const [note, setNote] = useState("");
  const close = useCaseChange(id, () => api.POST("/api/v1/admin/help/{id}/close", { params: { path: { id } }, body: { text: note.trim() } }));
  return (
    <Card>
      <form
        className="flex flex-col gap-3"
        onSubmit={(event) => {
          event.preventDefault();
          close.mutate(undefined);
        }}
      >
        <Field label={t("caseCloseWhat")}>{(props) => <textarea {...props} className={area} maxLength={2000} value={note} onChange={(event) => setNote(event.target.value)} />}</Field>
        <Failure error={close.error} own={errors} />
        <Button type="submit" variant="outline" className="self-start" disabled={!note.trim() || close.isPending}>
          {t("caseClose")}
        </Button>
      </form>
    </Card>
  );
}
