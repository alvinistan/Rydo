import { Button, Card } from "@marketplace/design-system";
import { errorText, Field, loginStaff } from "@marketplace/web-core";
import { useMutation } from "@tanstack/react-query";
import { QRCodeSVG } from "qrcode.react";
import { useState } from "react";
import { useTranslation } from "react-i18next";

const errors = { LOGIN_WRONG: "errorLogin", CODE_WRONG: "errorStaffCode" } as const;

/** Email and password first, then the code of the authenticator app. The first time, the app is set up here. */
export function StaffLogin() {
  const { t } = useTranslation();
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [code, setCode] = useState("");
  const first = useMutation({ mutationFn: () => loginStaff({ email: email.trim(), password }) });
  const second = useMutation({ mutationFn: () => loginStaff({ email: email.trim(), password, code }) });
  const step = first.data;
  const { mutate, isPending, error } = step ? second : first;
  const setup = step?.next === "SET_UP_AUTHENTICATOR";

  return (
    <Card className="mx-auto w-full max-w-md">
      <form
        noValidate
        onSubmit={(event) => {
          event.preventDefault();
          mutate();
        }}
        className="flex flex-col gap-5"
      >
        <h1 className="text-2xl font-bold">{t(setup ? "staffSetupTitle" : "staffTitle")}</h1>
        {!step && (
          <>
            <Field label={t("staffEmail")} type="email" autoComplete="username" autoFocus value={email} onChange={(e) => setEmail(e.target.value)} />
            <Field label={t("staffPassword")} type="password" autoComplete="current-password" value={password} onChange={(e) => setPassword(e.target.value)} />
          </>
        )}
        {step && (
          <>
            <p className="text-muted">{t(setup ? "staffSetupHelp" : "staffCodeHelp")}</p>
            {setup && step.setupUri && (
              <>
                <QRCodeSVG value={step.setupUri} size={200} marginSize={4} className="mx-auto" title={t("staffSetupTitle")} />
                <p className="text-sm">
                  {t("staffSetupKey")} <code className="font-semibold break-all" data-testid="setup-key">{step.setupSecret}</code>
                </p>
              </>
            )}
            <Field
              label={t("codeLabel")}
              inputMode="numeric"
              autoComplete="one-time-code"
              autoFocus
              maxLength={6}
              value={code}
              onChange={(e) => setCode(e.target.value.replace(/\D/g, ""))}
            />
          </>
        )}
        {error && (
          <p role="alert" className="font-medium text-danger">
            {t(errorText(error, errors))}
          </p>
        )}
        <Button type="submit" disabled={isPending || (step ? code.length !== 6 : !email.trim() || !password)}>
          {t(step ? "signIn" : "staffNext")}
        </Button>
      </form>
    </Card>
  );
}
