import type { components } from "@marketplace/api-client";
import { Button, Facts, Panel, Status } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { parseMobileNumber } from "@marketplace/shared-types";
import { api, CheckPill, type Company, Failure, Field, useCompany, useDates, Waiting } from "@marketplace/web-core";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { useState } from "react";
import { useTranslation } from "react-i18next";
import { Link } from "react-router";
import { NoCompany } from "./no-company";

type Topic = components["schemas"]["CompanyAlertTopic"];
type Terms = components["schemas"]["CompanyTerms"];

const ALERTS = ["company-alerts"];
const errors = { COMPANY_SUSPENDED: "errorCompanySuspended" } as const;

const topics = {
  BOOKINGS: "ownSettingsBookings",
  FEW_BOOKINGS: "ownSettingsFew",
  HIRE_REQUESTS: "ownSettingsHire",
  PAPERS: "ownSettingsPapers",
  REVIEWS: "ownSettingsReviews",
} as const satisfies Record<Topic, MessageKey>;

const services = { RETURN_TRIP: "tripReturnTrips", SCHEDULED: "serviceTitle", PRIVATE_HIRE: "leadTitle" } as const satisfies Record<Terms["product"], MessageKey>;

export function SettingsPage() {
  const { t } = useTranslation();
  const company = useCompany();
  if (company.data === undefined) return <Waiting error={company.error} retry={company.refetch} />;
  if (company.data === null) return <NoCompany />;
  return (
    <div className="flex max-w-6xl flex-col gap-5">
      <h1 className="text-2xl font-bold">{t("ownSettings")}</h1>
      <div className="flex flex-wrap items-start gap-5">
        <div className="flex min-w-0 flex-[3_1_420px] flex-col gap-5">
          <Profile company={company.data} />
          <AlertChoice />
        </div>
        <div className="flex min-w-0 flex-[2_1_300px] flex-col gap-5">
          <Links company={company.data} />
          <PlatformTerms />
        </div>
      </div>
    </div>
  );
}

function Profile({ company }: { company: Company }) {
  const { t } = useTranslation();
  const queries = useQueryClient();
  const [phone, setPhone] = useState(company.phone);
  const [town, setTown] = useState(company.town ?? "");
  const [checked, setChecked] = useState(false);
  const number = parseMobileNumber(phone);
  const save = useMutation({
    mutationFn: async (body: { phone: string; town: string }) => api.PUT("/api/v1/owner/contact", { body }),
    onSuccess: () => queries.invalidateQueries(),
  });
  return (
    <Panel title={t("ownSettingsProfile")}>
      <form
        noValidate
        className="flex flex-col gap-4"
        onSubmit={(event) => {
          event.preventDefault();
          setChecked(true);
          if (number && town.trim()) save.mutate({ phone: number, town: town.trim() });
        }}
      >
        <Facts rows={[[t("ownSettingsName"), company.displayName]]} />
        <p className="text-sm text-muted">{t("ownSettingsNameHelp")}</p>
        <Field
          type="tel"
          label={t("ownSettingsPhone")}
          autoComplete="tel"
          maxLength={20}
          value={phone}
          onChange={(event) => {
            save.reset();
            setPhone(event.target.value);
          }}
          error={checked && !number ? t("errorPhone") : undefined}
        />
        <p className="text-sm text-muted">{t("ownSettingsPhoneHelp")}</p>
        <Field
          label={t("ownTown")}
          maxLength={100}
          value={town}
          onChange={(event) => {
            save.reset();
            setTown(event.target.value);
          }}
          error={checked && !town.trim() ? t("errorNeeded") : undefined}
        />
        <Failure error={save.error} own={errors} />
        <div aria-live="polite">{save.isSuccess && <Status tone="success">{t("saved")}</Status>}</div>
        <Button type="submit" className="self-start" disabled={save.isPending}>
          {t("save")}
        </Button>
      </form>
    </Panel>
  );
}

/** Each switch saves at once. */
function AlertChoice() {
  const { t } = useTranslation();
  const queries = useQueryClient();
  const { data, error, refetch } = useQuery({ queryKey: ALERTS, queryFn: async ({ signal }) => (await api.GET("/api/v1/owner/alerts", { signal })).data });
  const save = useMutation({
    mutationFn: async (chosen: Topic[]) => (await api.PUT("/api/v1/owner/alerts", { body: { topics: chosen } })).data,
    onSuccess: (saved) => queries.setQueryData(ALERTS, saved),
  });
  return (
    <Panel title={t("ownSettingsTell")}>
      {!data ? (
        <Waiting part error={error} retry={refetch} />
      ) : (
        <ul className="flex flex-col divide-y divide-line">
          {(Object.keys(topics) as Topic[]).map((topic) => (
            <li key={topic}>
              <label className="flex min-h-14 cursor-pointer items-center justify-between gap-4 font-semibold">
                {t(topics[topic])}
                <input
                  type="checkbox"
                  role="switch"
                  className="size-6 shrink-0 accent-blue"
                  checked={data.topics.includes(topic)}
                  disabled={save.isPending}
                  onChange={(event) => save.mutate(event.target.checked ? [...data.topics, topic] : data.topics.filter((one) => one !== topic))}
                />
              </label>
            </li>
          ))}
        </ul>
      )}
      <Failure error={save.error} />
      <div aria-live="polite">{save.isSuccess && <Status tone="success">{t("saved")}</Status>}</div>
      <p className="text-sm text-muted">{t("ownSettingsAlways")}</p>
    </Panel>
  );
}

function Links({ company }: { company: Company }) {
  const { t } = useTranslation();
  const bank = company.bankAccounts[0];
  const links = [
    { to: "/registration", label: "ownRegistration", state: company.status },
    { to: "/bank-account", label: "ownBank", state: bank?.status },
    { to: "/drivers", label: "ownDrivers", state: undefined },
    { to: "/account", label: "ownSettingsAccount", state: undefined },
  ] as const;
  return (
    <Panel title={t("account")}>
      <ul className="flex flex-col divide-y divide-line">
        {links.map((link) => (
          <li key={link.to} className="flex flex-wrap items-center justify-between gap-2 py-1">
            <Link to={link.to} className="inline-flex min-h-11 items-center font-semibold text-blue-dark underline">
              {t(link.label)}
            </Link>
            {link.state && <CheckPill status={link.state} />}
          </li>
        ))}
      </ul>
    </Panel>
  );
}

/** Services with the same terms stand together. */
function PlatformTerms() {
  const { t } = useTranslation();
  const { dayOfWeek } = useDates();
  const { data, error, refetch } = useQuery({ queryKey: ["company-terms"], queryFn: async ({ signal }) => (await api.GET("/api/v1/owner/terms", { signal })).data });
  const payouts = useQuery({ queryKey: ["earnings"], queryFn: async ({ signal }) => (await api.GET("/api/v1/owner/earnings", { signal })).data });
  const groups = new Map<string, Terms[]>();
  for (const one of data ?? []) {
    const key = JSON.stringify([one.commissionPercent, one.refunds]);
    groups.set(key, [...(groups.get(key) ?? []), one]);
  }
  return (
    <Panel title={t("ownSettingsPlatform")}>
      {!data && <Waiting part error={error} retry={refetch} />}
      {[...groups.values()].map((group) => (
        <div key={group[0]?.product} className="flex flex-col gap-2">
          {groups.size > 1 && <h3 className="font-bold">{group.map((one) => t(services[one.product])).join(", ")}</h3>}
          <Facts rows={[[t("ownSettingsCommission"), `${group[0]?.commissionPercent}%`]]} />
          <p className="font-semibold">{t("ownSettingsRefund")}</p>
          <ul className="flex flex-col gap-1 text-muted">
            {group[0]?.refunds.map((step) => (
              <li key={step.hoursBefore}>{t(step.hoursBefore > 0 ? "ownSettingsFrom" : "ownSettingsLater", { hours: step.hoursBefore, percent: step.percent })}</li>
            ))}
          </ul>
        </div>
      ))}
      {payouts.data && <p>{t("earnNext", { day: dayOfWeek(payouts.data.nextPayoutOn) })}</p>}
      <p className="text-sm text-muted">{t("ownSettingsRulesHelp")}</p>
    </Panel>
  );
}
