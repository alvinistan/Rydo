import { Button } from "@marketplace/design-system";
import { isOpen } from "@marketplace/shared-types";
import { useState } from "react";
import { useTranslation } from "react-i18next";
import { Field } from "../field";
import { fileBody } from "../files";
import { PaperRow } from "../papers";
import { Failure } from "../private";
import { api } from "../session";
import { type DriverProfile, useChange } from "./api";
import { Message } from "./message";

const errors = { LICENCE_IN_USE: "errorLicenceUsed", DRIVER_LOCKED: "errorLocked" } as const;
const papers = [["LICENCE_FRONT", true], ["LICENCE_BACK", false], ["PHOTO", false]] as const;

/** Name, licence number and papers of the driver who is logged in. With `sentLater`, another button on the page sends them. */
export function LicenceForm({ profile, sentLater }: { profile: DriverProfile; sentLater?: boolean }) {
  const { t } = useTranslation();
  const [name, setName] = useState(profile.fullName);
  const [licence, setLicence] = useState(profile.licenceNumber ?? "");
  const [checked, setChecked] = useState(false);
  const number = licence.replace(/[\s-]/g, "").toUpperCase();
  const fine = name.trim() !== "" && /^[A-Z0-9]{5,15}$/.test(number);
  const save = useChange(() => api.PUT("/api/v1/driver/profile", { body: { fullName: name.trim(), licenceNumber: number } }));
  const send = useChange(({ type, file, expiresOn }: { type: (typeof papers)[number][0]; file: File; expiresOn: string | undefined }) =>
    api.POST("/api/v1/driver/documents", { params: { query: { type, ...(expiresOn && { expiresOn }) } }, ...fileBody(file) }),
  );
  const submit = useChange(() => api.POST("/api/v1/driver/submit"));
  const open = isOpen(profile.verificationStatus);
  return (
    <>
      {profile.message && <Message text={profile.message} />}
      {open && (
        <form
          noValidate
          className="flex flex-col gap-4"
          onSubmit={(event) => {
            event.preventDefault();
            setChecked(true);
            if (fine) save.mutate();
          }}
        >
          <div className="grid gap-4 sm:grid-cols-2">
            <Field label={t("fullName")} maxLength={100} value={name} onChange={(e) => setName(e.target.value)} error={checked && !name.trim() ? t("errorFullName") : undefined} />
            <Field label={t("licenceNumber")} autoComplete="off" maxLength={20} value={licence} onChange={(e) => setLicence(e.target.value)} error={checked && !fine ? t("errorLicence") : undefined} />
          </div>
          <Button type="submit" variant="outline" className="self-start" disabled={save.isPending}>
            {t("save")}
          </Button>
        </form>
      )}
      {profile.joined &&
        papers.map(([type, ends]) => (
          <PaperRow
            key={type}
            type={type}
            ends={ends}
            papers={profile.documents}
            locked={profile.verificationStatus === "PENDING" || profile.state === "SUSPENDED"}
            send={(file, expiresOn) => send.mutateAsync({ type, file, expiresOn })}
          />
        ))}
      <Failure error={save.error ?? submit.error} own={errors} />
      {open && !sentLater && profile.joined && (
        <Button className="self-start" disabled={profile.missing.length > 0 || submit.isPending} onClick={() => submit.mutate()}>
          {t("sendForCheck")}
        </Button>
      )}
      {profile.verificationStatus === "PENDING" && <p className="text-muted">{t("driverChecking")}</p>}
      {profile.verificationStatus === "VERIFIED" && <p className="text-muted">{t("driverReady")}</p>}
    </>
  );
}
