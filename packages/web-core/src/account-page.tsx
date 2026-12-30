import type { components } from "@marketplace/api-client";
import { Button, Card, MessagePage, Status } from "@marketplace/design-system";
import { languageNames } from "@marketplace/localization";
import { isLanguage, LANGUAGES } from "@marketplace/shared-types";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { useState } from "react";
import { useTranslation } from "react-i18next";
import { Navigate } from "react-router";
import { errorText } from "./errors";
import { Field } from "./field";
import { api, logout, useSessionStatus } from "./session";

type Me = components["schemas"]["Me"];
const KEY = ["me"];

export function AccountPage() {
  const { t } = useTranslation();
  const session = useSessionStatus();
  const me = useQuery({
    queryKey: KEY,
    queryFn: async ({ signal }) => (await api.GET("/api/v1/me", { signal })).data ?? null,
    enabled: session === "in",
    retry: false,
  });
  if (session === "out") return <Navigate to="/login" replace />;
  if (me.error) {
    return (
      <MessagePage title={t("errorTitle")}>
        <p className="text-muted">{t(errorText(me.error))}</p>
        <Button onClick={() => void me.refetch()}>{t("tryAgain")}</Button>
      </MessagePage>
    );
  }
  return me.data ? <AccountForm me={me.data} /> : <MessagePage title={t("loading")} />;
}

function AccountForm({ me }: { me: Me }) {
  const { t } = useTranslation();
  const queries = useQueryClient();
  const [name, setName] = useState(me.fullName ?? "");
  const [locale, setLocale] = useState(me.locale);
  const [checked, setChecked] = useState(false);
  const save = useMutation({
    mutationFn: async () => (await api.PUT("/api/v1/me", { body: { fullName: name.trim(), locale: isLanguage(locale) ? locale : "en" } })).data,
    onSuccess: (data) => queries.setQueryData(KEY, data),
  });
  const leave = useMutation({ mutationFn: logout });
  const failure = save.error ?? leave.error;

  return (
    <Card className="mx-auto w-full max-w-md">
      <form
        noValidate
        onSubmit={(event) => {
          event.preventDefault();
          setChecked(true);
          if (name.trim()) save.mutate();
        }}
        className="flex flex-col gap-5"
      >
        <h1 className="text-2xl font-bold">{t("account")}</h1>
        <p className="font-semibold">{me.phone ?? me.email}</p>
        <Field
          label={t("accountName")}
          autoComplete="name"
          maxLength={100}
          value={name}
          onChange={(e) => {
            save.reset();
            setName(e.target.value);
          }}
          error={checked && !name.trim() ? t("errorName") : undefined}
        />
        <Field label={t("accountLanguage")}>
          {(props) => (
            <select
              {...props}
              value={locale}
              onChange={(e) => {
                save.reset();
                setLocale(e.target.value);
              }}
            >
              {LANGUAGES.map((language) => (
                <option key={language} value={language} lang={language}>
                  {languageNames[language]}
                </option>
              ))}
            </select>
          )}
        </Field>
        {failure && (
          <p role="alert" className="text-danger">
            {t(errorText(failure))}
          </p>
        )}
        <div aria-live="polite">{save.isSuccess && <Status tone="success">{t("saved")}</Status>}</div>
        <Button type="submit" disabled={save.isPending}>
          {t("save")}
        </Button>
        <Button variant="outline" disabled={leave.isPending} onClick={() => leave.mutate()}>
          {t("signOut")}
        </Button>
      </form>
    </Card>
  );
}
