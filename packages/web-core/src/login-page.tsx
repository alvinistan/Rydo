import { Button, Card } from "@marketplace/design-system";
import { isLanguage, parseMobileNumber } from "@marketplace/shared-types";
import { useMutation } from "@tanstack/react-query";
import { type SyntheticEvent, useEffect, useState } from "react";
import { useTranslation } from "react-i18next";
import { Navigate, useLocation } from "react-router";
import { errorText } from "./errors";
import { Field } from "./field";
import { loginWithCode, requestCode, useSessionStatus } from "./session";

/** Login with a mobile number and an SMS code, for passengers and companies. */
export function LoginPage() {
  const session = useSessionStatus();
  // The page that needed the login.
  const next = (useLocation().state as { next?: string } | null)?.next ?? "/";
  const [phone, setPhone] = useState<string>();
  const [resendAfter, setResendAfter] = useState(60);
  if (session === "in") return <Navigate to={next} replace />;
  return (
    <Card className="mx-auto w-full max-w-md">
      {phone ? (
        <CodeStep phone={phone} resendAfter={resendAfter} onBack={() => setPhone(undefined)} />
      ) : (
        <PhoneStep
          onSent={(number, seconds) => {
            setResendAfter(seconds);
            setPhone(number);
          }}
        />
      )}
    </Card>
  );
}

function useLocale() {
  const { i18n } = useTranslation();
  return isLanguage(i18n.language) ? i18n.language : "en";
}

function PhoneStep({ onSent }: { onSent: (phone: string, resendAfter: number) => void }) {
  const { t } = useTranslation();
  const locale = useLocale();
  const [text, setText] = useState("");
  const [invalid, setInvalid] = useState(false);
  const send = useMutation({ mutationFn: (phone: string) => requestCode(phone, locale) });

  const submit = (event: SyntheticEvent) => {
    event.preventDefault();
    const phone = parseMobileNumber(text);
    setInvalid(!phone);
    if (phone) send.mutate(phone, { onSuccess: (sent) => onSent(phone, sent?.resendAfterSeconds ?? 60) });
  };
  const error = invalid ? t("errorPhone") : send.error ? t(errorText(send.error)) : undefined;

  return (
    <form noValidate onSubmit={submit} className="flex flex-col gap-5">
      <h1 className="text-2xl font-bold">{t("phoneTitle")}</h1>
      <p className="text-muted">{t("phoneHelp")}</p>
      <Field label={t("phoneNumber")} prefix="+94" type="tel" autoComplete="tel" autoFocus value={text} onChange={(e) => setText(e.target.value)} error={error} />
      <Button type="submit" disabled={send.isPending}>
        {t("sendCode")}
      </Button>
    </form>
  );
}

function CodeStep({ phone, resendAfter, onBack }: { phone: string; resendAfter: number; onBack: () => void }) {
  const { t } = useTranslation();
  const locale = useLocale();
  const [code, setCode] = useState("");
  const [seconds, setSeconds] = useState(resendAfter);
  const login = useMutation({ mutationFn: () => loginWithCode(phone, code, locale) });
  const resend = useMutation({ mutationFn: () => requestCode(phone, locale) });

  useEffect(() => {
    if (seconds <= 0) return;
    const timer = setTimeout(() => setSeconds(seconds - 1), 1000);
    return () => clearTimeout(timer);
  }, [seconds]);

  const failure = login.error ?? resend.error;
  return (
    <form
      noValidate
      onSubmit={(event) => {
        event.preventDefault();
        resend.reset();
        login.mutate();
      }}
      className="flex flex-col gap-5"
    >
      <h1 className="text-2xl font-bold">{t("codeTitle")}</h1>
      <p className="text-muted">
        {t("codeSentTo", { phone })}{" "}
        <button type="button" onClick={onBack} className="min-h-11 cursor-pointer font-medium text-blue-dark underline">
          {t("changeNumber")}
        </button>
      </p>
      <Field
        label={t("codeLabel")}
        inputMode="numeric"
        autoComplete="one-time-code"
        autoFocus
        maxLength={6}
        className="text-center text-2xl tracking-[0.5em]"
        value={code}
        onChange={(e) => setCode(e.target.value.replace(/\D/g, ""))}
        error={failure ? t(errorText(failure)) : undefined}
      />
      {seconds > 0 ? (
        <p className="text-sm text-muted">{t("codeWait", { seconds: String(seconds) })}</p>
      ) : (
        <Button
          variant="outline"
          disabled={resend.isPending}
          onClick={() => {
            login.reset();
            setCode("");
            resend.mutate(undefined, { onSuccess: (sent) => setSeconds(sent?.resendAfterSeconds ?? 60) });
          }}
        >
          {t("codeAgain")}
        </Button>
      )}
      <Button type="submit" disabled={code.length !== 6 || login.isPending}>
        {t("confirm")}
      </Button>
    </form>
  );
}
