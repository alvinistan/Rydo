import { Button, Card, MessagePage } from "@marketplace/design-system";
import { api, errorText, Field } from "@marketplace/web-core";
import { useMutation } from "@tanstack/react-query";
import { useState } from "react";
import { useTranslation } from "react-i18next";
import { Link, useLocation } from "react-router";
import { StaffLogin } from "../staff-login";

export const INVITATION = "/invitation";

/** What a visitor who is not logged in sees. Only the link for a new colleague opens without login. */
export function Gate() {
  const { pathname } = useLocation();
  return pathname === INVITATION ? <InvitationPage /> : <StaffLogin />;
}

const errors = { LINK_NOT_VALID: "inviteOver", PASSWORD_WEAK: "invitePasswordShort" } as const;

/** The secret is behind the # of the address, so that it never reaches the log of a server. */
export function InvitationPage() {
  const { t } = useTranslation();
  const token = useLocation().hash.slice(1);
  const [password, setPassword] = useState("");
  const [again, setAgain] = useState("");
  const [tried, setTried] = useState(false);
  const save = useMutation({ mutationFn: async () => (await api.POST("/api/v1/auth/invitation", { body: { token, password } })).data });
  const short = password.length < 12;
  const different = password !== again;

  if (!token) return <MessagePage title={t("inviteOver")} />;
  if (save.data) {
    return (
      <Card className="mx-auto flex w-full max-w-md flex-col gap-5">
        <h1 className="text-2xl font-bold">{t("inviteDone")}</h1>
        <p className="break-words">{t("inviteDoneHelp", { email: save.data.email })}</p>
        <Button asChild>
          <Link to="/" replace>
            {t("staffTitle")}
          </Link>
        </Button>
      </Card>
    );
  }
  return (
    <Card className="mx-auto w-full max-w-md">
      <form
        noValidate
        className="flex flex-col gap-5"
        onSubmit={(event) => {
          event.preventDefault();
          setTried(true);
          if (!short && !different) save.mutate();
        }}
      >
        <h1 className="text-2xl font-bold">{t("inviteTitle")}</h1>
        <p className="text-muted">{t("inviteHelp")}</p>
        <Field
          label={t("inviteNew")}
          type="password"
          autoComplete="new-password"
          maxLength={72}
          value={password}
          onChange={(event) => setPassword(event.target.value)}
          error={tried && short ? t("invitePasswordShort") : undefined}
        />
        <Field
          label={t("inviteAgain")}
          type="password"
          autoComplete="new-password"
          maxLength={72}
          value={again}
          onChange={(event) => setAgain(event.target.value)}
          error={tried && !short && different ? t("inviteDifferent") : undefined}
        />
        {save.error && (
          <p role="alert" className="font-medium text-danger">
            {t(errorText(save.error, errors))}
          </p>
        )}
        <Button type="submit" disabled={save.isPending}>
          {t("save")}
        </Button>
      </form>
    </Card>
  );
}
