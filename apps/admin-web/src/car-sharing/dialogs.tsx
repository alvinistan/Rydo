import { ApiError } from "@marketplace/api-client";
import { Button, cn, inputStyle } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { zodResolver } from "@hookform/resolvers/zod";
import { type ComponentProps, type ReactNode, useEffect, useId, useRef } from "react";
import { useForm } from "react-hook-form";
import { useTranslation } from "react-i18next";
import { z } from "zod";
import { type Approval, type ApprovalInput, type Change, useSaveApproval } from "./api";
import { kindList, kinds, methodList, methods } from "./names";

const message = (key: MessageKey) => key;
const text = (min: number, max: number) =>
  z.string().trim().min(1, message("errorRequired")).min(min, message("errorTooShort")).max(max, message("errorTooLong"));
const day = z.string().min(1, message("errorRequired"));
/** Today in Sri Lanka, as a date input writes it. */
const today = () => new Intl.DateTimeFormat("en-CA", { timeZone: "Asia/Colombo" }).format();

const approvalSchema = z
  .object({
    pricingMethod: z.enum(methodList),
    kind: z.enum(kindList),
    approvedBy: text(3, 200),
    document: text(10, 500),
    validFrom: day,
    validUntil: day,
  })
  .refine((v) => !v.validUntil || (v.validUntil >= v.validFrom && v.validUntil >= today()), {
    path: ["validUntil"],
    message: message("errorApprovalDates"),
  });
const endSchema = z.object({ reason: text(3, 500) });

const serverErrors: Record<string, MessageKey> = {
  APPROVAL_OVERLAPS: "errorApprovalOverlaps",
  APPROVAL_DATES_INVALID: "errorApprovalDates",
  APPROVAL_ALREADY_ENDED: "errorApprovalEnded",
  UNAUTHENTICATED: "errorAdminOnly",
  FORBIDDEN: "errorAdminOnly",
};

export type Start = Pick<ApprovalInput, "pricingMethod" | "kind">;

interface Closing {
  onClose: () => void;
  onSaved: () => void;
}

export function RecordDialog({ start, ...closing }: Closing & { start: Start }) {
  const { t } = useTranslation();
  const { register, handleSubmit, formState } = useForm<ApprovalInput>({
    defaultValues: { ...start, approvedBy: "", document: "", validFrom: today(), validUntil: "" },
    resolver: zodResolver(approvalSchema),
  });
  const error = (name: keyof ApprovalInput) => formState.errors[name]?.message as MessageKey | undefined;
  return (
    <FormDialog
      title="approvalRecord"
      action="actionSave"
      {...closing}
      onSubmit={(save) => handleSubmit((body) => save({ kind: "record", body }))}
    >
      <Field label="pricingMethod">
        {(field) => (
          <select {...field} {...register("pricingMethod")}>
            {methodList.map((method) => (
              <option key={method} value={method}>
                {t(methods[method])}
              </option>
            ))}
          </select>
        )}
      </Field>
      <Field label="approvalKind">
        {(field) => (
          <select {...field} {...register("kind")}>
            {kindList.map((kind) => (
              <option key={kind} value={kind}>
                {t(kinds[kind])}
              </option>
            ))}
          </select>
        )}
      </Field>
      <Field label="approvalBy" hint="approvalByHint" error={error("approvedBy")}>
        {(field) => <input autoComplete="off" {...field} {...register("approvedBy")} />}
      </Field>
      <Field label="approvalDocument" hint="approvalDocumentHint" error={error("document")}>
        {(field) => <textarea rows={2} {...field} {...register("document")} />}
      </Field>
      <div className="grid gap-5 sm:grid-cols-2">
        <Field label="approvalFrom" error={error("validFrom")}>
          {(field) => <input type="date" {...field} {...register("validFrom")} />}
        </Field>
        <Field label="approvalUntil" error={error("validUntil")}>
          {(field) => <input type="date" {...field} {...register("validUntil")} />}
        </Field>
      </div>
    </FormDialog>
  );
}

export function EndDialog({ approval, ...closing }: Closing & { approval: Approval }) {
  const { t } = useTranslation();
  const { register, handleSubmit, formState } = useForm({ defaultValues: { reason: "" }, resolver: zodResolver(endSchema) });
  return (
    <FormDialog
      title="approvalEndTitle"
      action="approvalEnd"
      {...closing}
      onSubmit={(save) => handleSubmit(({ reason }) => save({ kind: "end", id: approval.id, reason }))}
    >
      <p>
        <span className="font-semibold">
          {t(methods[approval.pricingMethod])}: {t(kinds[approval.kind])}
        </span>
        <br />
        {t("approvalEndNote")}
      </p>
      <Field label="approvalEndReason" error={formState.errors.reason?.message as MessageKey | undefined}>
        {(field) => <textarea rows={2} {...field} {...register("reason")} />}
      </Field>
    </FormDialog>
  );
}

interface FormDialogProps extends Closing {
  title: MessageKey;
  action: MessageKey;
  onSubmit: (save: (change: Change) => void) => ReturnType<ReturnType<typeof useForm>["handleSubmit"]>;
  children: ReactNode;
}

function FormDialog({ title, action, onClose, onSaved, onSubmit, children }: FormDialogProps) {
  const { t } = useTranslation();
  const dialog = useRef<HTMLDialogElement>(null);
  const titleId = useId();
  const change = useSaveApproval();
  const failure = change.error && ((change.error instanceof ApiError && serverErrors[change.error.code]) || "errorNotSaved");

  useEffect(() => dialog.current?.showModal(), []);

  return (
    <dialog
      ref={dialog}
      aria-labelledby={titleId}
      onClose={onClose}
      className="m-auto w-[min(36rem,calc(100vw-2rem))] rounded-2xl border border-line bg-surface p-0 text-navy backdrop:bg-navy/50"
    >
      <form
        noValidate
        onSubmit={(event) => void onSubmit((next) => change.mutate(next, { onSuccess: onSaved }))(event)}
        className="flex flex-col gap-5 p-6"
      >
        <h2 id={titleId} className="text-xl font-semibold">
          {t(title)}
        </h2>
        {children}
        {failure && (
          <p role="alert" className="font-medium text-danger">
            {t(failure)}
          </p>
        )}
        <div className="flex flex-wrap justify-end gap-3">
          <Button variant="outline" onClick={() => dialog.current?.close()}>
            {t("actionCancel")}
          </Button>
          <Button type="submit" disabled={change.isPending}>
            {t(change.isPending ? "actionSaving" : action)}
          </Button>
        </div>
      </form>
    </dialog>
  );
}

interface FieldProps {
  label: MessageKey;
  hint?: MessageKey;
  error?: MessageKey | undefined;
  children: (field: Pick<ComponentProps<"input">, "id" | "className" | "aria-invalid" | "aria-describedby">) => ReactNode;
}

function Field({ label, hint, error, children }: FieldProps) {
  const { t } = useTranslation();
  const id = useId();
  const note = error ?? hint;
  return (
    <div className="flex min-w-0 flex-col gap-1.5">
      <label htmlFor={id} className="text-sm font-semibold">
        {t(label)}
      </label>
      {children({
        id,
        className: cn(inputStyle, error && "border-danger"),
        "aria-invalid": error !== undefined,
        "aria-describedby": note && `${id}-note`,
      })}
      {note && (
        <span id={`${id}-note`} className={cn("text-sm", error ? "text-danger" : "text-muted")}>
          {t(note)}
        </span>
      )}
    </div>
  );
}
