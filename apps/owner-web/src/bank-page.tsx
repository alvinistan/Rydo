import { Card } from "@marketplace/design-system";
import { BankAccounts, BankForm, useCompany, Waiting } from "@marketplace/web-core";
import { useTranslation } from "react-i18next";
import { NoCompany } from "./no-company";

export function BankPage() {
  const { t } = useTranslation();
  const company = useCompany();
  if (company.data === undefined) return <Waiting error={company.error} retry={company.refetch} />;
  if (!company.data) return <NoCompany />;
  const accounts = company.data.bankAccounts;
  const waiting = accounts.some((account) => account.status === "PENDING");
  return (
    <div className="flex max-w-4xl flex-col gap-5">
      <h1 className="text-2xl font-bold">{t("ownBank")}</h1>
      <BankAccounts accounts={accounts} />
      {!waiting && <BankForm company={company.data} />}
      <div className="grid gap-5 sm:grid-cols-2">
        <Card className="flex flex-col gap-1.5 p-5">
          <h2 className="text-lg font-bold">{t("ownPayouts")}</h2>
          <p className="text-muted">{t("ownPayoutsHelp")}</p>
        </Card>
        <Card className="flex flex-col gap-1.5 p-5">
          <h2 className="text-lg font-bold">{t("ownBankChange")}</h2>
          <p className="text-muted">{t("ownBankChangeHelp")}</p>
        </Card>
      </div>
    </div>
  );
}
