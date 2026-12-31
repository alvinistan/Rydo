import { Button, Card, Facts, Panel } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { isOpen } from "@marketplace/shared-types";
import { CheckPill, Failure, Message, useDates, useSessionStatus, type Vehicle, Waiting } from "@marketplace/web-core";
import { useTranslation } from "react-i18next";
import { Link } from "react-router";
import { Dashboard } from "./dashboard";
import { carMessage, carStatus, missingParts, type Part, type Registration, toSend } from "./registration";
import { useRegistration, useSend } from "./use-registration";

const parts: Record<Part, [MessageKey, string]> = {
  about: ["shareAbout", "/share-your-car/about"],
  licence: ["shareDrivingLicence", "/share-your-car/licence"],
  bank: ["ownBank", "/share-your-car/licence"],
};

/** What car owners need before they start, and afterwards the state of everything they sent. */
export function SharePage() {
  const { t } = useTranslation();
  const session = useSessionStatus();
  if (session === "checking") return <Waiting retry={() => undefined} />;
  return session === "in" ? <Mine /> : <Start title={t("shareTitle")} />;
}

function Mine() {
  const { t } = useTranslation();
  const { data, error, retry } = useRegistration();
  if (!data) return <Waiting error={error} retry={retry} />;
  return data.sharing.status === "DRAFT" && !data.sharing.emergencyPhone ? <Start title={t("shareTitle")} /> : <Overview registration={data} />;
}

function Start({ title }: { title: string }) {
  const { t } = useTranslation();
  return (
    <div className="flex max-w-3xl flex-col gap-5">
      <h1 className="text-3xl font-bold text-balance">{title}</h1>
      <Panel title={t("shareNeeds")}>
        <Facts
          rows={[
            [t("shareYou"), t("shareNeedsYou")],
            [t("shareYourCar"), t("shareNeedsCar")],
            [t("shareForPayouts"), t("shareNeedsBank")],
          ]}
        />
      </Panel>
      <p>{t("shareWeCheck")}</p>
      <p className="text-muted">{t("shareSameLogin")}</p>
      <Button asChild className="self-start">
        <Link to="/share-your-car/about">{t("shareRegister")}</Link>
      </Button>
    </div>
  );
}

function Overview({ registration }: { registration: Registration }) {
  const { t } = useTranslation();
  const { company, driver, vehicles, sharing } = registration;
  const send = useSend();
  const missing = missingParts(registration);
  const bank = company?.bankAccounts[0];
  const rows = [
    ["about", company?.status, company?.message],
    ["licence", driver?.state === "SUSPENDED" ? "SUSPENDED" : driver?.verificationStatus, driver?.message],
    ["bank", bank?.status, bank?.reason],
  ] as const;
  const drives = sharing.status === "VERIFIED" && vehicles.length > 0 && driver?.joined;
  const Title = drives ? "h2" : "h1";
  return (
    <div className="flex max-w-3xl flex-col gap-5">
      {drives && <Dashboard registration={registration} />}
      <Title className={drives ? "text-xl font-bold" : "text-2xl font-bold"}>{t("shareStatus")}</Title>
      {sharing.message && <Message text={sharing.message} />}
      {sharing.status === "VERIFIED" && <p>{t("shareApproved")}</p>}
      {sharing.status === "PENDING" && <p className="text-muted">{t("shareChecking")}</p>}
      <Panel title={t("shareCarOwner")} action={<CheckPill status={sharing.status} />}>
        {rows.map(([part, status, message]) => (
          <div key={part} className="flex flex-col gap-1 border-b border-line pb-3 last:border-0 last:pb-0">
            <div className="flex flex-wrap items-center justify-between gap-x-4">
              <Link to={parts[part][1]} className="inline-flex min-h-11 items-center font-semibold text-blue-dark underline">
                {t(parts[part][0])}
              </Link>
              <CheckPill status={status ?? "DRAFT"} />
            </div>
            {message && <p className="break-words text-danger">{message}</p>}
          </div>
        ))}
        {missing.length > 0 && <p className="text-muted">{t("shareStillNeeded", { parts: missing.map((part) => t(parts[part][0])).join(", ") })}</p>}
        <Failure error={send.error} />
        {toSend(registration).length > 0 && (
          <Button className="self-start" disabled={send.isPending} onClick={() => send.mutate({ registration })}>
            {t("sendForCheck")}
          </Button>
        )}
      </Panel>
      <h2 className="text-xl font-bold">{t("shareMyCars")}</h2>
      {vehicles.length === 0 && <p className="text-muted">{t("ownVehicleNone")}</p>}
      {vehicles.map((car) => (
        <Car key={car.id} car={car} registration={registration} />
      ))}
      {company && (
        <Button asChild variant="outline" className="self-start">
          <Link to="/share-your-car/cars/new">{t("shareAddCar")}</Link>
        </Button>
      )}
      {!drives && vehicles.length > 0 && driver?.joined && (
        <Button asChild className="self-start">
          <Link to="/share-your-car/trips">{t("rideMine")}</Link>
        </Button>
      )}
    </div>
  );
}

function Car({ car, registration }: { car: Vehicle; registration: Registration }) {
  const { t } = useTranslation();
  const { day } = useDates();
  const { sharing } = registration;
  const status = carStatus(car, sharing);
  const message = carMessage(car, sharing);
  const seats = sharing.cars.find((c) => c.vehicleId === car.id)?.maxSharedSeats;
  const ends = (type: string) => {
    const date = car.documents.find((paper) => paper.type === type)?.expiresOn;
    return date && day(date);
  };
  const open = isOpen(status);
  return (
    <Card className="flex flex-col gap-3 p-5">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <h3 className="text-lg font-bold">
          {car.title}, {car.registrationNumber}
        </h3>
        <CheckPill status={status} />
      </div>
      {message && <Message text={message} />}
      {status === "VERIFIED" && seats !== undefined && <p>{t("shareSeatsOffered", { count: seats })}</p>}
      <Facts
        rows={[
          [t("shareInsuranceEnds"), ends("INSURANCE")],
          [t("shareRevenueEnds"), ends("REVENUE_LICENCE")],
        ]}
      />
      <div className="flex flex-wrap gap-3">
        <Button asChild variant="outline">
          <Link to={`/share-your-car/cars/${car.id}`} aria-label={`${t("shareCarPapers")}: ${car.registrationNumber}`}>
            {t("shareCarPapers")}
          </Link>
        </Button>
        {status !== "SUSPENDED" && status !== "PENDING" && (
          <Button asChild variant="outline">
            <Link to={`/share-your-car/cars/${car.id}/features`} aria-label={`${t(open ? "sendForCheck" : "shareFeatures")}: ${car.registrationNumber}`}>
              {t(open ? "sendForCheck" : "shareFeatures")}
            </Link>
          </Button>
        )}
      </div>
    </Card>
  );
}
