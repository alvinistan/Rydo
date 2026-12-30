import { Button, Facts, Panel } from "@marketplace/design-system";
import { isOpen, parseMobileNumber } from "@marketplace/shared-types";
import { api, Failure, Field, Message, PaperRow, sendCompanyPaper, useChange, Waiting } from "@marketplace/web-core";
import { useState } from "react";
import { useTranslation } from "react-i18next";
import type { Registration } from "./registration";
import { StepPage } from "./steps";
import { useRegistration } from "./use-registration";

const errors = { COMPANY_LOCKED: "errorLocked", DRIVER_HAS_COMPANY: "errorDriverTaken" } as const;
type PaperType = Parameters<typeof sendCompanyPaper>[0];

export function AboutPage() {
  const { t } = useTranslation();
  const { data, error, retry } = useRegistration();
  const [editing, setEditing] = useState(false);
  const send = useChange(({ type, file }: { type: PaperType; file: File }) => sendCompanyPaper(type, file));
  if (!data) return <Waiting error={error} retry={retry} />;
  const { company, sharing } = data;
  const open = !company || isOpen(company.status);
  // A van owner is registered already. Only what is missing there is asked for too.
  const others = company?.missing.filter((type) => !type.startsWith("IDENTITY")) ?? [];
  return (
    <StepPage step={1} title="shareAbout" next={company ? { to: "/share-your-car/licence", label: "shareNextLicence" } : undefined}>
      {company?.message && <Message text={company.message} />}
      {!company || editing || !sharing.emergencyPhone ? (
        <Details registration={data} onDone={() => setEditing(false)} />
      ) : (
        <Panel
          title={t("ownDetails")}
          action={
            <Button variant="outline" onClick={() => setEditing(true)}>
              {t("ownEdit")}
            </Button>
          }
        >
          <Facts
            rows={[
              [t("fullName"), company.fullName],
              [t("ownPhone"), company.phone],
              [t("shareEmergency"), sharing.emergencyPhone],
            ]}
          />
        </Panel>
      )}
      {company && (
        <Panel title={t("shareIdentity")}>
          {["IDENTITY_FRONT", "IDENTITY_BACK", ...others].map((type) => (
            <PaperRow key={type} type={type} papers={company.documents} locked={!open} send={(file) => send.mutateAsync({ type: type as PaperType, file })} />
          ))}
        </Panel>
      )}
    </StepPage>
  );
}

function Details({ registration, onDone }: { registration: Registration; onDone: () => void }) {
  const { t } = useTranslation();
  const { company, driver, sharing } = registration;
  // Checked details and those of a van company stay as they are.
  const person = !company || (company.carSharingOnly && isOpen(company.status));
  const [name, setName] = useState(company?.fullName ?? "");
  const [identity, setIdentity] = useState("");
  const [phone, setPhone] = useState(sharing.emergencyPhone?.replace("+94", "") ?? "");
  const [checked, setChecked] = useState(false);
  const identityNumber = identity.replace(/\s/g, "").toUpperCase();
  const emergency = parseMobileNumber(phone);
  const wrong = { name: person && !name.trim(), identity: person && !/^(\d{9}[VX]|\d{12})$/.test(identityNumber), phone: !emergency };
  const save = useChange(async () => {
    let phoneNumber = company?.phone;
    if (person) {
      const body = { type: "INDIVIDUAL" as const, fullName: name.trim(), identityNumber, carSharingOnly: true };
      const { data } = await (company ? api.PUT("/api/v1/owner", { body }) : api.POST("/api/v1/owner", { body }));
      phoneNumber = data?.phone;
    }
    await api.PUT("/api/v1/car-sharing/emergency-contact", { body: { phone: emergency ?? "" } });
    // The owner drives, with the own number.
    if (!driver && phoneNumber) await api.POST("/api/v1/drivers", { body: { fullName: name.trim(), phone: phoneNumber } });
  });
  return (
    <Panel title={t("ownDetails")}>
      <form
        noValidate
        className="flex flex-col gap-4"
        onSubmit={(event) => {
          event.preventDefault();
          setChecked(true);
          if (!Object.values(wrong).includes(true)) save.mutate(undefined, { onSuccess: onDone });
        }}
      >
        {person && (
          <>
            <Field label={t("ownNameHint")} autoComplete="name" maxLength={100} value={name} onChange={(e) => setName(e.target.value)} error={checked && wrong.name ? t("errorNeeded") : undefined} />
            <Field label={t("ownIdentityNumber")} autoComplete="off" maxLength={15} value={identity} onChange={(e) => setIdentity(e.target.value)} error={checked && wrong.identity ? t("errorIdentity") : undefined} />
          </>
        )}
        <Field label={t("shareEmergency")} prefix="+94" type="tel" autoComplete="off" value={phone} onChange={(e) => setPhone(e.target.value)} error={checked && wrong.phone ? t("errorPhone") : undefined} />
        <p className="text-sm text-muted">{t("shareEmergencyHint")}</p>
        <Failure error={save.error} own={errors} />
        <Button type="submit" className="self-start" disabled={save.isPending}>
          {t("save")}
        </Button>
      </form>
    </Panel>
  );
}
