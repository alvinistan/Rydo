import { Button, Card } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { useDates, Waiting } from "@marketplace/web-core";
import { useTranslation } from "react-i18next";
import { Link } from "react-router";
import { EmergencyBanner } from "../help/pages";
import { useFewBookings } from "../moves-page";
import { OnTheRoad } from "../trips/on-the-road";
import { type CheckKind, useDashboard } from "./api";

export const names = {
  help: "adminHelp",
  companies: "adminCompanies",
  vehicles: "adminVehicles",
  drivers: "adminDrivers",
  "bank-accounts": "adminBankAccounts",
  "car-owners": "adminCarOwners",
  "shared-cars": "adminSharedCars",
} as const satisfies Record<CheckKind | "help", MessageKey>;

const titles = { ...names, refunds: "refundsWaiting", deposits: "dashLate", payouts: "dashPayouts", transfers: "adminMoves" } as const;

export function DashboardPage() {
  const { t } = useTranslation();
  const { dayOf } = useDates();
  const { data, error, refetch } = useDashboard();
  const few = useFewBookings();
  if (!data) return <Waiting error={error} retry={refetch} own={{ FORBIDDEN: "errorAdminOnly" }} />;
  const cards = [
    ["help", data.help],
    ["vehicles", data.vehicles],
    ["drivers", data.drivers],
    ["companies", data.companies],
    ["bank-accounts", data.bankAccounts],
    ["car-owners", data.carOwners],
    ["shared-cars", data.sharedCars],
    ["refunds", data.refunds],
    ["deposits", data.latePayments],
    ["payouts", data.payouts],
    ...(few.data ? ([["transfers", { count: few.data.length, oldest: undefined }]] as const) : []),
  ] as const;
  return (
    <div className="flex max-w-5xl flex-col gap-5">
      <h1 className="text-2xl font-bold">{t("adminDashboard")}</h1>
      <EmergencyBanner />
      <div className="grid gap-4 sm:grid-cols-2">
        {cards.map(([kind, { count, oldest }]) => (
          <Card key={kind} className="flex flex-col gap-1.5 p-5">
            <h2 className="text-lg font-bold">{t(titles[kind])}</h2>
            <p className="font-semibold">{count === 0 ? t("reviewNoneWaiting") : t("reviewWaiting", { count })}</p>
            {oldest && <p className="text-muted">{t("reviewOldest", { date: dayOf(oldest) })}</p>}
            <Button asChild variant="outline" className="mt-2 self-start">
              <Link to={`/${kind}`} aria-label={`${t("reviewSee")}: ${t(titles[kind])}`}>
                {t("reviewSee")}
              </Link>
            </Button>
          </Card>
        ))}
      </div>
      <OnTheRoad />
    </div>
  );
}
