import { Facts, Panel } from "@marketplace/design-system";
import { api, CheckPill, Waiting } from "@marketplace/web-core";
import { useTranslation } from "react-i18next";
import { Link, useParams } from "react-router";
import { type CompanyCheck, useCheck, useDecide } from "./api";
import { CheckHeader, type Decided, DecisionPanel, History, Papers, possible } from "./decision";

export function CompanyPage() {
  const { id = "" } = useParams();
  const path = { params: { path: { id } } };
  const { data, error, refetch } = useCheck("companies", id, () => api.GET("/api/v1/admin/owners/{id}", path));
  if (!data) return <Waiting error={error} retry={refetch} own={{ COMPANY_NOT_FOUND: "notFoundTitle" }} />;
  return <Check key={id} company={data} />;
}

function Check({ company }: { company: CompanyCheck }) {
  const { t } = useTranslation();
  const path = { params: { path: { id: company.id } } };
  const decide = useDecide("companies", company.id, (body: Decided) => api.POST("/api/v1/admin/owners/{id}/decision", { ...path, body }));
  // The bank book is checked with its bank account.
  const papers = company.documents.filter((paper) => paper.type !== "BANK_PROOF");
  return (
    <div className="flex flex-col gap-5">
      <CheckHeader kind="companies" id={company.id} title={company.displayName} detail={[company.town, company.phone].filter(Boolean).join(", ")} status={company.status} saved={decide.isSuccess} />
      <div className="grid items-start gap-5 xl:grid-cols-[2fr_1fr]">
        <div className="flex min-w-0 flex-col gap-5">
          <Panel title={t("reviewCompare")}>
            <Facts
              rows={[
                [t("fullName"), company.fullName],
                [t("reviewIdentityNumber"), company.identityNumber],
                [t("ownWho"), t(company.type === "BUSINESS" ? "ownBusiness" : "ownPrivate")],
                [t("ownBusinessNumber"), company.businessRegistrationNumber],
                [t("ownAddress"), company.address],
                [t("ownTown"), company.town],
              ]}
            />
            {company.carSharingOnly && <p className="text-muted">{t("reviewOnlyCars")}</p>}
          </Panel>
          <Papers
            papers={papers}
            open={(documentId) =>
              api.GET("/api/v1/admin/owners/{id}/documents/{documentId}", { params: { path: { id: company.id, documentId } }, parseAs: "blob" })
            }
          />
        </div>
        <div className="flex min-w-0 flex-col gap-5">
          <DecisionPanel key={company.status} options={possible(company.status)} papers={papers} error={decide.error} busy={decide.isPending} onDecide={(d) => decide.mutate(d)} />
          {company.status === "VERIFIED" && (
            <Panel title={t("rules")}>
              <p className="text-muted">{t("rulesForHelp")}</p>
              <Link to={`/business-rules?company=${company.id}`} className="inline-flex min-h-11 items-center text-blue-dark underline">
                {t("rulesForOpen")}
              </Link>
            </Panel>
          )}
          {company.bankAccounts.length > 0 && (
            <Panel title={t("adminBankAccounts")}>
              {company.bankAccounts.map((account) => (
                <div key={account.id} className="flex flex-wrap items-center justify-between gap-2">
                  <Link to={`/bank-accounts/${account.id}`} className="inline-flex min-h-11 items-center text-blue-dark underline">
                    {t("ownBankEnding", { bank: account.bankName, digits: account.lastDigits })}
                  </Link>
                  <CheckPill status={account.status} />
                </div>
              ))}
            </Panel>
          )}
          <History entries={company.history} />
        </div>
      </div>
    </div>
  );
}
