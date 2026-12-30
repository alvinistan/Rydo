import { Facts, Panel } from "@marketplace/design-system";
import { api, PrivateFile, Waiting } from "@marketplace/web-core";
import { useTranslation } from "react-i18next";
import { useParams } from "react-router";
import { type BankAccountCheck, useCheck, useDecide } from "./api";
import { CheckHeader, type Decided, DecisionPanel } from "./decision";

export function BankAccountPage() {
  const { id = "" } = useParams();
  const { data, error, refetch } = useCheck("bank-accounts", id, () => api.GET("/api/v1/admin/bank-accounts/{id}", { params: { path: { id } } }));
  if (!data) return <Waiting error={error} retry={refetch} own={{ BANK_ACCOUNT_NOT_FOUND: "notFoundTitle" }} />;
  return <Check key={id} account={data} />;
}

function Check({ account }: { account: BankAccountCheck }) {
  const { t } = useTranslation();
  const path = { params: { path: { id: account.id } } };
  const decide = useDecide("bank-accounts", account.id, ({ decision, message }: Decided) =>
    api.POST("/api/v1/admin/bank-accounts/{id}/decision", { ...path, body: { approved: decision === "APPROVE", ...(message && { message }) } }),
  );
  return (
    <div className="flex flex-col gap-5">
      <CheckHeader kind="bank-accounts" id={account.id} title={account.company} detail={t("reviewNoMoney")} status={account.status} saved={decide.isSuccess} />
      <div className="grid items-start gap-5 xl:grid-cols-[2fr_1fr]">
        <Panel title={t("reviewBankProof")}>
          <PrivateFile
            id={account.id}
            alt={t("reviewBankProof")}
            className="h-96"
            load={() => api.GET("/api/v1/admin/bank-accounts/{id}/proof", { ...path, parseAs: "blob" })}
          />
        </Panel>
        <div className="flex min-w-0 flex-col gap-5">
          <Panel title={t("reviewCompare")}>
            <Facts
              rows={[
                [t("ownHolder"), account.holderName],
                [t("reviewOwnerName"), account.fullName],
                [t("ownAccountNumber"), account.accountNumber],
                [t("ownBankName"), account.bankName],
                [t("ownBranch"), `${account.branchName}, ${account.branchCode}`],
              ]}
            />
            {account.alsoUsedBy.length > 0 ? (
              <p className="rounded-xl bg-danger/10 p-3 font-semibold text-danger">{t("reviewUsedElsewhere", { names: account.alsoUsedBy.join(", ") })}</p>
            ) : (
              <p className="text-muted">{t("reviewUsedOnce")}</p>
            )}
            {account.reason && <p className="wrap-anywhere">{account.reason}</p>}
          </Panel>
          <DecisionPanel
            key={account.status}
            options={account.status === "PENDING" ? ["APPROVE", "REJECT"] : []}
            error={decide.error}
            busy={decide.isPending}
            onDecide={(d) => decide.mutate(d)}
          />
        </div>
      </div>
    </div>
  );
}
