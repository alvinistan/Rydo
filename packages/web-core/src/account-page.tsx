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
import { Failure } from "./private";
import { api, logout, useSessionStatus } from "./session";

type Me = components["schemas"]["Me"];
const KEY = ["me"];

/** @param nic whether a passenger can give the identity card number here */
export function AccountPage({ nic = false }: { nic?: boolean }) {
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
  return me.data ? (
    <div className="mx-auto flex w-full max-w-md flex-col gap-5">
      <AccountForm me={me.data} />
      {nic && <NicForm ending={me.data.nicEnding} />}
    </div>
  ) : (
    <MessagePage title={t("loading")} />
  );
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
    <Card>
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

/** Only the last characters ever come back from the server. */
function NicForm({ ending }: { ending: string | undefined }) {
  const { t } = useTranslation();
  const queries = useQueryClient();
  const [number, setNumber] = useState("");
  const onSuccess = (data: Me | undefined) => {
    queries.setQueryData(KEY, data);
    setNumber("");
  };
  const save = useMutation({ mutationFn: async () => (await api.PUT("/api/v1/me/nic", { body: { nic: number.trim() } })).data, onSuccess });
  const remove = useMutation({ mutationFn: async () => (await api.DELETE("/api/v1/me/nic")).data, onSuccess });
  return (
    <Card>
      <form
        noValidate
        className="flex flex-col gap-4"
        onSubmit={(event) => {
          event.preventDefault();
          if (number.trim()) save.mutate();
        }}
      >
        <h2 className="text-lg font-bold">{t("nicNumber")}</h2>
        <p className="text-sm text-muted">{t("nicHelp")}</p>
        <div aria-live="polite">{ending && <Status tone="success">{t("nicSaved", { ending })}</Status>}</div>
        {ending ? (
          <Button variant="outline" disabled={remove.isPending} onClick={() => remove.mutate()}>
            {t("nicRemove")}
          </Button>
        ) : (
          <>
            <Field label={t("nicNumber")} autoComplete="off" autoCapitalize="characters" maxLength={20} value={number} onChange={(event) => setNumber(event.target.value)} />
            <Button type="submit" variant="outline" disabled={!number.trim() || save.isPending}>
              {t("nicSave")}
            </Button>
          </>
        )}
        <Failure error={save.error ?? remove.error} own={{ NIC_WRONG: "nicWrong" }} />
      </form>
    </Card>
  );
}
