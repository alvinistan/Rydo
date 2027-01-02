import { Button, Panel } from "@marketplace/design-system";
import { languageNames, type MessageKey } from "@marketplace/localization";
import { api, Failure, Field, type Language, LANGUAGES, parseMobileNumber, useDates, Waiting } from "@marketplace/web-core";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { useEffect, useState } from "react";
import { useTranslation } from "react-i18next";
import { Link } from "react-router";
import { errors, type HelpCaseRow, useCaseChange, useCases, WAITING } from "./api";
import { allowSound, canSound, sound } from "./sound";

const AGAIN = 2_500;

/** On every page of the admin website. It rings until somebody of the team takes the emergency. */
export function Alarm() {
  const { t } = useTranslation();
  const { data } = useCases(WAITING);
  const ringing = data?.filter((one) => one.topic === "EMERGENCY" && !one.takenAt) ?? [];
  const ids = ringing.map((one) => one.id).join();
  const silent = useRinging(ids, t("caseNow"), t("alarmOpen"));
  if (!ids) return null;
  return (
    <section aria-label={t("caseNow")} role="alert" className="mb-6 flex flex-col gap-3 rounded-2xl bg-danger p-4 text-white">
      <ul className="flex flex-col gap-4">
        {ringing.map((one) => (
          <li key={one.id}>
            <Ringing one={one} />
          </li>
        ))}
      </ul>
      {silent && <p className="font-semibold">{t("alarmClick")}</p>}
    </section>
  );
}

function Ringing({ one }: { one: HelpCaseRow }) {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const take = useCaseChange(one.id, () => api.POST("/api/v1/admin/help/{id}/take", { params: { path: { id: one.id } } }));
  return (
    <div className="flex flex-wrap items-center justify-between gap-3">
      <Link to={`/help/${one.id}`} className="flex min-h-11 min-w-0 flex-col justify-center underline">
        <span className="text-lg font-bold">{t("caseNow")}</span>
        <span>{[one.name, dayTime(one.updatedAt)].filter(Boolean).join(", ")}</span>
      </Link>
      <Button variant="outline" disabled={take.isPending} onClick={() => take.mutate(undefined)}>
        {t("alarmTake")}
      </Button>
      {take.error && <p className="w-full font-semibold">{t("alarmNotTaken")}</p>}
    </div>
  );
}

/** @returns true while the browser does not allow the sound yet */
function useRinging(ids: string, title: string, text: string) {
  const [silent, setSilent] = useState(false);

  useEffect(() => {
    // The first click anywhere is enough for an alarm that comes later.
    const allow = () => void allowSound().then((on) => on && setSilent(false));
    document.addEventListener("pointerdown", allow);
    document.addEventListener("keydown", allow);
    return () => {
      document.removeEventListener("pointerdown", allow);
      document.removeEventListener("keydown", allow);
    };
  }, []);

  useEffect(() => {
    if (!ids) return;
    const ring = () => {
      sound();
      setSilent(!canSound());
    };
    void allowSound().then(ring);
    const timer = setInterval(ring, AGAIN);
    const before = document.title;
    document.title = `(!) ${title}`;
    const shown = canNotify() && Notification.permission === "granted" ? new Notification(title, { body: text, tag: "emergency", requireInteraction: true }) : undefined;
    return () => {
      clearInterval(timer);
      document.title = before;
      shown?.close();
    };
  }, [ids, title, text]);
  return silent;
}

const canNotify = () => typeof Notification !== "undefined";

interface PhoneInput {
  name: string;
  phone: string;
  locale: Language;
}

const phoneErrors = { ...errors, PHONE_KNOWN: "alarmKnown", TOO_MANY_PHONES: "alarmTooMany" } as const satisfies Record<string, MessageKey>;
const PHONES = ["emergency-phones"];

/** Trying the sound of this computer, and the phones that get a text message. */
export function AlarmSettings() {
  const { t } = useTranslation();
  const [heard, setHeard] = useState<boolean>();
  const test = async () => {
    setHeard(await allowSound());
    sound();
    if (canNotify() && Notification.permission === "default") await Notification.requestPermission();
  };
  return (
    <div className="grid items-start gap-5 lg:grid-cols-2">
      <Panel title={t("alarmTitle")}>
        <p>{t("alarmHelp")}</p>
        <Button variant="outline" className="self-start" onClick={() => void test()}>
          {t("alarmTest")}
        </Button>
        <p role="status" className="empty:hidden">
          {heard === undefined ? "" : t(heard ? "alarmHeard" : "alarmNoSound")}
        </p>
      </Panel>
      <Phones />
    </div>
  );
}

function Phones() {
  const { t } = useTranslation();
  const queries = useQueryClient();
  const phones = useQuery({ queryKey: PHONES, queryFn: async ({ signal }) => (await api.GET("/api/v1/admin/emergency-phones", { signal })).data ?? [], retry: false });
  const [name, setName] = useState("");
  const [number, setNumber] = useState("");
  const [locale, setLocale] = useState<Language>("en");
  const [wrong, setWrong] = useState(false);
  const add = useMutation({
    mutationFn: async (body: PhoneInput) => (await api.POST("/api/v1/admin/emergency-phones", { body })).data,
    onSuccess: (data) => {
      queries.setQueryData(PHONES, data);
      setName("");
      setNumber("");
    },
  });
  const remove = useMutation({
    mutationFn: (id: string) => api.DELETE("/api/v1/admin/emergency-phones/{id}", { params: { path: { id } } }),
    onSettled: () => queries.invalidateQueries({ queryKey: PHONES }),
  });
  return (
    <Panel title={t("alarmPhones")}>
      <p>{t("alarmPhonesHelp")}</p>
      {!phones.data ? (
        <Waiting part error={phones.error} retry={phones.refetch} own={errors} />
      ) : phones.data.length === 0 ? (
        <p className="font-semibold text-danger">{t("alarmPhonesNone")}</p>
      ) : (
        <ul>
          {phones.data.map((one) => (
            <li key={one.id} className="flex flex-wrap items-center justify-between gap-2 border-b border-line py-1">
              <span className="min-w-0 break-words">
                <span className="font-semibold">{one.name}</span>
                <span className="block text-sm text-muted">{`${one.phone}, ${languageNames[one.locale]}`}</span>
              </span>
              <Button variant="outline" disabled={remove.isPending} aria-label={`${t("alarmRemove")}: ${one.name}`} onClick={() => remove.mutate(one.id)}>
                {t("alarmRemove")}
              </Button>
            </li>
          ))}
        </ul>
      )}
      <Failure error={remove.error} own={phoneErrors} />
      <form
        noValidate
        className="flex flex-col gap-3"
        onSubmit={(event) => {
          event.preventDefault();
          const phone = parseMobileNumber(number);
          setWrong(!phone);
          if (phone) add.mutate({ name: name.trim(), phone, locale });
        }}
      >
        <Field label={t("alarmPhoneName")} maxLength={100} autoComplete="off" value={name} onChange={(event) => setName(event.target.value)} />
        <Field
          label={t("phoneNumber")}
          prefix="+94"
          type="tel"
          autoComplete="off"
          value={number}
          onChange={(event) => setNumber(event.target.value)}
          error={wrong ? t("errorPhone") : undefined}
        />
        <Field label={t("alarmLanguage")}>
          {(props) => (
            <select {...props} value={locale} onChange={(event) => setLocale(event.target.value as Language)}>
              {LANGUAGES.map((language) => (
                <option key={language} value={language}>
                  {languageNames[language]}
                </option>
              ))}
            </select>
          )}
        </Field>
        <Failure error={add.error} own={phoneErrors} />
        <Button type="submit" className="self-start" disabled={!name.trim() || !number.trim() || add.isPending}>
          {t("alarmAdd")}
        </Button>
      </form>
    </Panel>
  );
}
