import { ApiError } from "@marketplace/api-client";
import { Button, cn, inputStyle } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { zodResolver } from "@hookform/resolvers/zod";
import { useEffect, useId, useRef } from "react";
import { useForm } from "react-hook-form";
import { useTranslation } from "react-i18next";
import { type Catalogue, useSaveChange } from "./api";
import { type Editing, type Field, formFor, type Values } from "./forms";

const serverErrors: Record<string, MessageKey> = {
  CATALOGUE_DUPLICATE: "errorDuplicate",
  UNAUTHENTICATED: "errorAdminOnly",
  FORBIDDEN: "errorAdminOnly",
};

interface EntryDialogProps {
  editing: Editing;
  catalogue: Catalogue;
  onClose: () => void;
  onSaved: () => void;
}

export function EntryDialog({ editing, catalogue, onClose, onSaved }: EntryDialogProps) {
  const { t } = useTranslation();
  const dialog = useRef<HTMLDialogElement>(null);
  const titleId = useId();
  const save = useSaveChange();
  const form = formFor(editing, catalogue);
  const { register, handleSubmit, watch, formState } = useForm<Values>({
    defaultValues: form.values,
    resolver: zodResolver(form.schema),
  });

  useEffect(() => {
    dialog.current?.showModal();
    dialog.current?.querySelector<HTMLElement>("input:not([aria-readonly]), select:not([aria-readonly])")?.focus();
  }, []);

  const submit = handleSubmit((values) => save.mutate(form.toChange(values), { onSuccess: onSaved }));
  const visible = (field: Field) => field.name !== "referencePassengerSeats" || watch("capacityStatus") === "REFERENCE_ONLY";
  const failure = save.error && ((save.error instanceof ApiError && serverErrors[save.error.code]) || "errorNotSaved");

  return (
    <dialog
      ref={dialog}
      aria-labelledby={titleId}
      onClose={onClose}
      className="m-auto w-[min(36rem,calc(100vw-2rem))] rounded-2xl border border-line bg-surface p-0 text-navy backdrop:bg-navy/50"
    >
      <form noValidate onSubmit={(event) => void submit(event)} className="flex flex-col gap-5 p-6">
        <h2 id={titleId} className="text-xl font-semibold">
          {t(form.title)}
        </h2>
        {form.fields.filter(visible).map((field) => (
          <FormField
            key={field.name}
            field={field}
            locked={field.fixed === true && editing.entry !== undefined}
            error={formState.errors[field.name]?.message as MessageKey | undefined}
            register={register(field.name)}
          />
        ))}
        {failure && (
          <p role="alert" className="font-medium text-danger">
            {t(failure)}
          </p>
        )}
        <div className="flex flex-wrap justify-end gap-3">
          <Button variant="outline" onClick={() => dialog.current?.close()}>
            {t("actionCancel")}
          </Button>
          <Button type="submit" disabled={save.isPending}>
            {t(save.isPending ? "actionSaving" : "actionSave")}
          </Button>
        </div>
      </form>
    </dialog>
  );
}

interface FormFieldProps {
  field: Field;
  locked: boolean;
  error: MessageKey | undefined;
  register: ReturnType<ReturnType<typeof useForm<Values>>["register"]>;
}

function FormField({ field, locked, error, register }: FormFieldProps) {
  const { t } = useTranslation();
  const id = useId();
  const noteId = `${id}-note`;
  const shared = {
    ...register,
    id,
    "aria-invalid": error !== undefined,
    "aria-describedby": error || field.hint ? noteId : undefined,
    // Locked inputs still send their value, which a disabled input would not.
    "aria-readonly": locked || undefined,
    className: cn(inputStyle, error && "border-danger", locked && "pointer-events-none bg-canvas text-muted"),
    tabIndex: locked ? -1 : undefined,
  };
  const note = (error || field.hint) && (
    <span id={noteId} className={cn("text-sm", error ? "text-danger" : "text-muted")}>
      {t(error ?? field.hint!)}
    </span>
  );

  if (field.type === "checkbox") {
    return (
      <div className="flex flex-col gap-1">
        <label htmlFor={id} className="flex min-h-11 items-center gap-3 font-medium">
          <input type="checkbox" {...register} id={id} aria-describedby={shared["aria-describedby"]} className="size-5 accent-blue" />
          {t(field.label)}
        </label>
        {note}
      </div>
    );
  }
  return (
    <div className="flex flex-col gap-1.5">
      <label htmlFor={id} className="text-sm font-semibold">
        {t(field.label)}
      </label>
      {field.type === "select" && (
        <select {...shared}>
          {field.name !== "capacityStatus" && <option value="">{t("notChosen")}</option>}
          {field.options?.map(({ value, label, text }) => (
            <option key={value} value={value}>
              {label ? t(label) : text}
            </option>
          ))}
        </select>
      )}
      {field.type === "area" && <textarea rows={3} {...shared} />}
      {(field.type === "text" || field.type === "number") && (
        <input readOnly={locked} inputMode={field.type === "number" ? "numeric" : undefined} autoComplete="off" {...shared} />
      )}
      {note}
    </div>
  );
}
