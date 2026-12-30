import type { components } from "@marketplace/api-client";
import { Button, Card, Facts, Panel } from "@marketplace/design-system";
import { isOpen } from "@marketplace/shared-types";
import {
  api,
  CheckPill,
  type Company,
  Failure,
  Field,
  Message,
  PaperRow,
  sendCompanyPaper,
  useChange,
  useCompany,
  Waiting,
} from "@marketplace/web-core";
import { useState } from "react";
import { useTranslation } from "react-i18next";
import { Link } from "react-router";

type Input = components["schemas"]["CompanyInput"];
const errors = { COMPANY_LOCKED: "errorLocked", BUSINESS_DETAILS_NEEDED: "errorNeeded" } as const;

export function RegistrationPage() {
  const { t } = useTranslation();
  const company = useCompany();
  if (company.data === undefined) return <Waiting error={company.error} retry={company.refetch} />;
  return (
    <div className="flex max-w-4xl flex-col gap-5">
      <div className="flex flex-wrap items-center gap-3">
        <h1 className="text-2xl font-bold">{t(company.data ? "ownRegistration" : "ownRegisterTitle")}</h1>
        {company.data && <CheckPill status={company.data.status} />}
      </div>
      {company.data ? <Registration company={company.data} /> : <Details />}
      <Card className="flex flex-col gap-1.5">
        <h2 className="text-lg font-bold">{t("ownOneAccount")}</h2>
        <p className="text-muted">{t("ownOneAccountHelp")}</p>
      </Card>
    </div>
  );
}

function Registration({ company }: { company: Company }) {
  const { t } = useTranslation();
  const [editing, setEditing] = useState(false);
  const open = isOpen(company.status);
  // Registered for Car Sharing. With an address and its proof, the same account can offer vans.
  const addsVans = company.carSharingOnly && company.status !== "SUSPENDED";
  const send = useChange(({ type, file }: { type: Parameters<typeof sendCompanyPaper>[0]; file: File }) => sendCompanyPaper(type, file));
  const submit = useChange(() => api.POST("/api/v1/owner/submit"));
  const types = ["IDENTITY_FRONT", "IDENTITY_BACK", ...(company.carSharingOnly ? [] : ["ADDRESS_PROOF" as const]), ...(company.type === "BUSINESS" ? ["BUSINESS_REGISTRATION" as const] : [])] as const;
  return (
    <>
      {company.message && <Message text={company.message} />}
      {company.status === "PENDING" && <p className="text-muted">{t("ownChecking")}</p>}
      {addsVans && <p className="text-muted">{t("ownAddVans")}</p>}
      {editing ? (
        <Details company={company} onDone={() => setEditing(false)} />
      ) : (
        <Panel
          title={t("ownDetails")}
          action={
            (open || (addsVans && company.status === "VERIFIED")) && (
              <Button variant="outline" onClick={() => setEditing(true)}>
                {t("ownEdit")}
              </Button>
            )
          }
        >
          <Facts
            rows={[
              [t("fullName"), company.fullName],
              [t("ownBusinessName"), company.businessName],
              [t("ownBusinessNumber"), company.businessRegistrationNumber],
              [t("ownAddress"), company.address],
              [t("ownTown"), company.town],
              [t("ownPhone"), company.phone],
            ]}
          />
        </Panel>
      )}
      <Panel title={t("ownPapers")}>
        {types.map((type) => (
          <PaperRow key={type} type={type} papers={company.documents} locked={!open} send={(file) => send.mutateAsync({ type, file })} />
        ))}
      </Panel>
      {open && (
        <div className="flex flex-col items-start gap-3">
          <Failure error={submit.error} own={errors} />
          <Button disabled={company.missing.length > 0 || editing || submit.isPending} onClick={() => submit.mutate()}>
            {t("sendForCheck")}
          </Button>
          {company.missing.length > 0 && <p className="text-muted">{t("errorPapersMissing")}</p>}
        </div>
      )}
      {!open && company.bankAccounts.length === 0 && (
        <Button asChild className="self-start">
          <Link to="/bank-account">{t("ownTodoBank")}</Link>
        </Button>
      )}
    </>
  );
}

/** The first time this registers the company, later it changes the details. */
function Details({ company, onDone }: { company?: Company; onDone?: () => void }) {
  const { t } = useTranslation();
  const [input, setInput] = useState<Input>({
    type: company?.type ?? "INDIVIDUAL",
    fullName: company?.fullName ?? "",
    businessName: company?.businessName ?? "",
    businessRegistrationNumber: company?.businessRegistrationNumber ?? "",
    identityNumber: "",
    address: company?.address ?? "",
    town: company?.town ?? "",
  });
  const [checked, setChecked] = useState(false);
  const save = useChange((body: Input) => (company ? api.PUT("/api/v1/owner", { body }) : api.POST("/api/v1/owner", { body })));
  const business = input.type === "BUSINESS";
  const identity = input.identityNumber.replace(/\s/g, "").toUpperCase();
  const missing = (text: string | undefined) => !text?.trim();
  const wrong = {
    identity: !/^(\d{9}[VX]|\d{12})$/.test(identity),
    business: business && (missing(input.businessName) || missing(input.businessRegistrationNumber)),
    rest: missing(input.fullName) || missing(input.address) || missing(input.town),
  };
  const needed = (text: string | undefined) => (checked && missing(text) ? t("errorNeeded") : undefined);
  const set = (change: Partial<Input>) => setInput({ ...input, ...change });
  return (
    <Panel title={t("ownDetails")}>
      <form
        noValidate
        className="flex flex-col gap-4"
        onSubmit={(event) => {
          event.preventDefault();
          setChecked(true);
          if (wrong.identity || wrong.business || wrong.rest) return;
          const { businessName, businessRegistrationNumber, ...common } = input;
          const body = { ...common, identityNumber: identity };
          save.mutate(business ? { ...body, businessName: businessName ?? "", businessRegistrationNumber: businessRegistrationNumber ?? "" } : body, {
            onSuccess: onDone,
          });
        }}
      >
        <fieldset className="flex flex-wrap gap-x-6 gap-y-1">
          <legend className="mb-1 text-sm font-semibold">{t("ownWho")}</legend>
          {(["INDIVIDUAL", "BUSINESS"] as const).map((type) => (
            <label key={type} className="flex min-h-11 items-center gap-2">
              <input type="radio" name="type" className="size-5" checked={input.type === type} onChange={() => set({ type })} />
              {t(type === "BUSINESS" ? "ownBusiness" : "ownPrivate")}
            </label>
          ))}
        </fieldset>
        <div className="grid gap-4 sm:grid-cols-2">
          <Field label={t("ownNameHint")} autoComplete="name" maxLength={100} value={input.fullName} onChange={(e) => set({ fullName: e.target.value })} error={needed(input.fullName)} />
          <Field label={t("ownIdentityNumber")} maxLength={15} value={input.identityNumber} onChange={(e) => set({ identityNumber: e.target.value })} error={checked && wrong.identity ? t("errorIdentity") : undefined} />
          {business && (
            <>
              <Field label={t("ownBusinessName")} autoComplete="organization" maxLength={100} value={input.businessName} onChange={(e) => set({ businessName: e.target.value })} error={needed(input.businessName)} />
              <Field label={t("ownBusinessNumber")} maxLength={50} value={input.businessRegistrationNumber} onChange={(e) => set({ businessRegistrationNumber: e.target.value })} error={needed(input.businessRegistrationNumber)} />
            </>
          )}
          <Field label={t("ownAddress")} autoComplete="street-address" maxLength={300} value={input.address} onChange={(e) => set({ address: e.target.value })} error={needed(input.address)} />
          <Field label={t("ownTown")} autoComplete="address-level2" maxLength={100} value={input.town} onChange={(e) => set({ town: e.target.value })} error={needed(input.town)} />
        </div>
        <Failure error={save.error} own={errors} />
        <div className="flex flex-wrap gap-3">
          <Button type="submit" disabled={save.isPending}>
            {t("save")}
          </Button>
          {onDone && (
            <Button variant="outline" onClick={onDone}>
              {t("ownCancel")}
            </Button>
          )}
        </div>
      </form>
    </Panel>
  );
}
