import type { components } from "@marketplace/api-client";
import { Button, Card, Panel } from "@marketplace/design-system";
import { api, CheckPill, Failure, Field, PaperRow, useDates, Waiting } from "@marketplace/web-core";
import { useState } from "react";
import { useTranslation } from "react-i18next";
import { type Company, sendCompanyPaper, useBanks, useChange, useCompany } from "./api";
import { NoCompany } from "./no-company";

type Input = components["schemas"]["BankAccountInput"];
const errors = { BANK_ACCOUNT_WAITING: "errorBankWaiting", BANK_PROOF_MISSING: "errorPapersMissing" } as const;
const EMPTY: Input = { bankCode: "", branchCode: "", branchName: "", accountNumber: "", holderName: "" };

export function BankPage() {
  const { t } = useTranslation();
  const { dayOf } = useDates();
  const company = useCompany();
  if (company.data === undefined) return <Waiting error={company.error} retry={company.refetch} />;
  if (!company.data) return <NoCompany />;
  const accounts = company.data.bankAccounts;
  const waiting = accounts.some((account) => account.status === "PENDING");
  return (
    <div className="flex max-w-4xl flex-col gap-5">
      <h1 className="text-2xl font-bold">{t("ownBank")}</h1>
      {accounts.map((account) => (
        <Card key={account.id} className="flex flex-col gap-2 p-5">
          <div className="flex flex-wrap items-center justify-between gap-3">
            <span className="font-semibold">{t("ownBankEnding", { bank: account.bankName, digits: account.lastDigits })}</span>
            <CheckPill status={account.status} />
          </div>
          <span className="text-muted">
            {account.holderName}, {account.branchName}, {dayOf(account.sentAt)}
          </span>
          {account.status === "REJECTED" && account.reason && <p className="font-medium text-danger">{account.reason}</p>}
        </Card>
      ))}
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

function BankForm({ company }: { company: Company }) {
  const { t } = useTranslation();
  const banks = useBanks();
  const [input, setInput] = useState(EMPTY);
  const [checked, setChecked] = useState(false);
  const paper = useChange((file: File) => sendCompanyPaper("BANK_PROOF", file));
  const save = useChange((body: Input) => api.POST("/api/v1/owner/bank-accounts", { body }));
  const proof = company.documents.some((d) => d.type === "BANK_PROOF" && d.status === "PENDING");
  const number = input.accountNumber.replace(/[\s-]/g, "");
  const wrong = {
    bank: !input.bankCode,
    branchCode: !/^\d{3}$/.test(input.branchCode),
    branch: !input.branchName.trim(),
    number: !/^\d{5,20}$/.test(number),
    holder: !input.holderName.trim(),
  };
  const set = (change: Partial<Input>) => setInput({ ...input, ...change });
  const say = (bad: boolean, text: "errorNeeded" | "errorDigits" = "errorNeeded") => (checked && bad ? t(text) : undefined);
  return (
    <Panel title={t("ownBankTitle")}>
      <p className="text-muted">{t("ownHolderHint")}</p>
      <PaperRow type="BANK_PROOF" papers={company.documents.filter((d) => d.type === "BANK_PROOF" && d.status !== "ACCEPTED")} send={(file) => paper.mutateAsync(file)} />
      <form
        noValidate
        className="flex flex-col gap-4"
        onSubmit={(event) => {
          event.preventDefault();
          setChecked(true);
          if (!Object.values(wrong).includes(true)) save.mutate({ ...input, accountNumber: number }, { onSuccess: () => setInput(EMPTY) });
        }}
      >
        <div className="grid gap-4 sm:grid-cols-2">
          <Field label={t("ownBankName")} error={say(wrong.bank)}>
            {(props) => (
              <select {...props} value={input.bankCode} onChange={(e) => set({ bankCode: e.target.value })}>
                <option value="">{t("ownBankChoose")}</option>
                {banks.data?.map((bank) => (
                  <option key={bank.code} value={bank.code}>
                    {bank.name}
                  </option>
                ))}
              </select>
            )}
          </Field>
          <Field label={t("ownBranch")} maxLength={100} value={input.branchName} onChange={(e) => set({ branchName: e.target.value })} error={say(wrong.branch)} />
          <Field label={t("ownBranchCode")} inputMode="numeric" maxLength={3} value={input.branchCode} onChange={(e) => set({ branchCode: e.target.value })} error={say(wrong.branchCode, "errorDigits")} />
          <Field label={t("ownAccountNumber")} inputMode="numeric" autoComplete="off" maxLength={30} value={input.accountNumber} onChange={(e) => set({ accountNumber: e.target.value })} error={say(wrong.number, "errorDigits")} />
          <Field label={t("ownHolder")} autoComplete="off" maxLength={100} value={input.holderName} onChange={(e) => set({ holderName: e.target.value })} error={say(wrong.holder)} />
        </div>
        <Failure error={save.error ?? banks.error} own={errors} />
        <Button type="submit" className="self-start" disabled={!proof || save.isPending}>
          {t("sendForCheck")}
        </Button>
      </form>
    </Panel>
  );
}
