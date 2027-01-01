import type { components } from "@marketplace/api-client";
import { cn } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { useTranslation } from "react-i18next";

export type Gender = components["schemas"]["PassengerGender"];

const words = { FEMALE: "genderWoman", MALE: "genderMan", UNDISCLOSED: "genderNone" } as const satisfies Record<Gender, MessageKey>;

/** Owners and drivers see only how many women and men travel. */
export function GenderChoice({ name, value, onChange, error }: { name: string; value: Gender | undefined; onChange: (gender: Gender) => void; error?: string | undefined }) {
  const { t } = useTranslation();
  return (
    <fieldset className="flex flex-col gap-1.5" aria-describedby={error ? `${name}-error` : undefined}>
      <legend className="mb-1.5 text-sm font-semibold">{t("genderTitle")}</legend>
      <div className="flex flex-wrap gap-2">
        {(Object.keys(words) as Gender[]).map((one) => (
          <label key={one} className={cn("flex min-h-11 cursor-pointer items-center gap-2 rounded-xl border-2 bg-surface px-4", one === value ? "border-blue" : error ? "border-danger" : "border-line")}>
            <input type="radio" name={name} checked={one === value} onChange={() => onChange(one)} className="size-5 shrink-0 accent-blue" />
            {t(words[one])}
          </label>
        ))}
      </div>
      {error && (
        <p id={`${name}-error`} role="alert" className="text-sm text-danger">
          {error}
        </p>
      )}
    </fieldset>
  );
}
