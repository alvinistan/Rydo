import { Panel } from "@marketplace/design-system";
import { CheckPill, Failure, LicenceForm, useDriverProfile } from "@marketplace/web-core";
import { useTranslation } from "react-i18next";

/** For owners who drive: the same steps as in the driver app. */
export function MyLicence() {
  const { t } = useTranslation();
  const profile = useDriverProfile();
  return (
    <Panel title={t("ownIDrive")} action={profile.data && <CheckPill status={profile.data.verificationStatus} />}>
      <Failure error={profile.error} />
      {profile.data && <LicenceForm profile={profile.data} />}
    </Panel>
  );
}
