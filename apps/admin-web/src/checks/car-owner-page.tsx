import { api, Waiting } from "@marketplace/web-core";
import { useTranslation } from "react-i18next";
import { useParams } from "react-router";
import { PayoutHold } from "../car-sharing/payout-hold";
import { type CarOwnerCheck, useCheck, useDecide } from "./api";
import { CheckHeader, type Decided, DecisionPanel, History, possible } from "./decision";
import { PartsPanel } from "./parts-panel";

export function CarOwnerPage() {
  const { id = "" } = useParams();
  const { data, error, refetch } = useCheck("car-owners", id, () => api.GET("/api/v1/admin/car-sharing/owners/{id}", { params: { path: { id } } }));
  if (!data) return <Waiting error={error} retry={refetch} own={{ NOT_FOUND: "notFoundTitle" }} />;
  return <Check key={id} owner={data} />;
}

/** The person as a whole. Identity, licence and bank account have their own pages. */
function Check({ owner }: { owner: CarOwnerCheck }) {
  const { t } = useTranslation();
  const path = { params: { path: { id: owner.id } } };
  const decide = useDecide("car-owners", owner.id, ({ decision, message }: Decided) =>
    api.POST("/api/v1/admin/car-sharing/owners/{id}/decision", { ...path, body: { decision, ...(message && { message }) } }),
  );
  return (
    <div className="flex flex-col gap-5">
      <CheckHeader kind="car-owners" id={owner.id} title={owner.name} detail="" status={owner.status} saved={decide.isSuccess} />
      <div className="grid items-start gap-5 xl:grid-cols-[2fr_1fr]">
        <div className="flex min-w-0 flex-col gap-5">
          <PartsPanel
            title={t("reviewPapers")}
            hint={t("reviewPapersFirst")}
            parts={[
              { name: t("reviewPerson"), to: `/companies/${owner.id}`, status: owner.identityStatus },
              { name: t("reviewLicence"), to: owner.driverId ? `/drivers/${owner.driverId}` : "/drivers", status: owner.licenceStatus },
              { name: t("ownBank"), to: owner.bankAccountId ? `/bank-accounts/${owner.bankAccountId}` : "/bank-accounts", status: owner.bankAccountStatus },
            ]}
          />
          {owner.cars.length > 0 && (
            <PartsPanel
              title={t("adminSharedCars")}
              parts={owner.cars.map((car) => ({ name: `${car.title}, ${car.registrationNumber}`, to: `/shared-cars/${car.id}`, status: car.status }))}
            />
          )}
        </div>
        <div className="flex min-w-0 flex-col gap-5">
          <DecisionPanel key={owner.status} options={possible(owner.status)} error={decide.error} busy={decide.isPending} onDecide={(d) => decide.mutate(d)} />
          <PayoutHold ownerId={owner.id} />
          <History entries={owner.history} />
        </div>
      </div>
    </div>
  );
}
