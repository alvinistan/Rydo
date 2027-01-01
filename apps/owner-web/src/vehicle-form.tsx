import { Button } from "@marketplace/design-system";
import { api, Failure, Field, SeatPlan, type SeatTemplate, templateNames, useCatalogue, useChange, useSeatTemplates, vanPlan, type Vehicle, type VehicleInput, Waiting } from "@marketplace/web-core";
import { useState } from "react";
import { useTranslation } from "react-i18next";

const errors = {
  REGISTRATION_IN_USE: "errorPlateUsed",
  REGISTRATION_NUMBER_WRONG: "errorPlate",
  VEHICLE_LOCKED: "errorLocked",
} as const;

const unique = (list: string[]) => [...new Set(list)];

/** Adds a vehicle or changes one. After approval, only what was not checked can change. */
export function VehicleForm({ vehicle, onDone, onCancel }: { vehicle?: Vehicle; onDone: (id: string) => void; onCancel?: () => void }) {
  const { t, i18n } = useTranslation();
  const catalogue = useCatalogue();
  const fixed = vehicle?.verificationStatus === "VERIFIED";
  const [brand, setBrand] = useState<string>();
  const [model, setModel] = useState<string>();
  const [variantId, setVariantId] = useState(vehicle?.variantId ?? "");
  const [plate, setPlate] = useState(vehicle?.registrationNumber ?? "");
  const [year, setYear] = useState(vehicle ? String(vehicle.manufactureYear) : "");
  const [seats, setSeats] = useState(vehicle ? String(vehicle.declaredSeats) : "");
  const [template, setTemplate] = useState<SeatTemplate>(vehicle?.seatTemplate ?? "STANDARD");
  const [ac, setAc] = useState(vehicle?.airConditioned ?? true);
  const [bags, setBags] = useState(vehicle?.luggagePieces === undefined ? "" : String(vehicle.luggagePieces));
  const [colour, setColour] = useState(vehicle?.colour ?? "");
  const [features, setFeatures] = useState<Record<string, string>>(vehicle?.features ?? {});
  const [checked, setChecked] = useState(false);
  const places = Number(seats);
  const templates = useSeatTemplates(places >= 1 && places <= 60 ? places : undefined).data ?? [];
  const save = useChange(async (body: VehicleInput) => {
    const { data } = vehicle
      ? await api.PUT("/api/v1/vehicles/{id}", { params: { path: { id: vehicle.id } }, body })
      : await api.POST("/api/v1/vehicles", { body });
    return data;
  });
  if (!catalogue.data) return <Waiting part error={catalogue.error} retry={catalogue.refetch} />;

  const { variants } = catalogue.data;
  const chosen = variants.find((v) => v.id === variantId);
  const brandNow = brand ?? chosen?.brandName ?? "";
  const modelNow = model ?? chosen?.modelName ?? "";
  const models = unique(variants.filter((v) => v.brandName === brandNow).map((v) => v.modelName));
  const codes = variants.filter((v) => v.brandName === brandNow && v.modelName === modelNow);
  const whole = (text: string, from: number, to: number) => /^\d+$/.test(text) && Number(text) >= from && Number(text) <= to;
  const wrong = {
    variant: !variantId,
    plate: !plate.trim(),
    year: !whole(year, 1950, new Date().getFullYear() + 1),
    seats: !whole(seats, 1, 60),
    bags: bags !== "" && !whole(bags, 0, 100),
  };
  const choose = (value: string, set: (value: string) => void, options: { value: string; text: string }[], label: string, error?: string) => (
    <Field label={label} error={error}>
      {(props) => (
        <select {...props} disabled={fixed || options.length === 0} value={value} onChange={(e) => set(e.target.value)}>
          <option value="">{t("ownChoose")}</option>
          {options.map((o) => (
            <option key={o.value} value={o.value}>
              {o.text}
            </option>
          ))}
        </select>
      )}
    </Field>
  );
  const shown = templates.find((one) => one.template === template);
  const plan = shown ?? templates[0];
  const same = (list: string[]) => list.map((text) => ({ value: text, text }));
  const pickModel = (name: string, brandName = brandNow) => {
    setModel(name);
    // One variant only: there is nothing to choose.
    const left = variants.filter((v) => v.brandName === brandName && v.modelName === name);
    setVariantId(left.length === 1 && left[0] ? left[0].id : "");
  };
  const named = (feature: { name: string; nameTa?: string; nameSi?: string }) =>
    (i18n.language === "ta" ? feature.nameTa : i18n.language === "si" ? feature.nameSi : undefined) ?? feature.name;

  return (
    <form
      noValidate
      className="flex flex-col gap-4"
      onSubmit={(event) => {
        event.preventDefault();
        setChecked(true);
        if (Object.values(wrong).includes(true)) return;
        save.mutate(
          {
            variantId,
            registrationNumber: plate.trim(),
            manufactureYear: Number(year),
            passengerSeats: Number(seats),
            airConditioned: ac,
            features,
            // After approval the layout is changed next to these details, within the confirmed seats.
            ...(!fixed && { seatTemplate: template }),
            ...(bags !== "" && { luggagePieces: Number(bags) }),
            ...(colour.trim() && { colour: colour.trim() }),
            ...(vehicle?.fuelType && { fuelType: vehicle.fuelType }),
            ...(vehicle?.transmission && { transmission: vehicle.transmission }),
            ...(vehicle?.luggageNote && { luggageNote: vehicle.luggageNote }),
          },
          { onSuccess: (saved) => saved && onDone(saved.id) },
        );
      }}
    >
      <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
        {choose(brandNow, (name) => { setBrand(name); pickModel("", name); }, same(unique(variants.map((v) => v.brandName))), t("ownBrand"))}
        {choose(modelNow, (name) => pickModel(name), same(models), t("ownModel"))}
        {choose(
          variantId,
          setVariantId,
          codes.map((v) => ({ value: v.id, text: [v.modelCode, v.name].filter(Boolean).join(", ") })),
          t("ownVariant"),
          checked && wrong.variant ? t("errorNeeded") : undefined,
        )}
        <Field label={t("ownYear")} inputMode="numeric" maxLength={4} disabled={fixed} value={year} onChange={(e) => setYear(e.target.value)} error={checked && wrong.year ? t("errorYear") : undefined} />
        <Field label={t("ownPlate")} autoComplete="off" maxLength={20} disabled={fixed} value={plate} onChange={(e) => setPlate(e.target.value)} error={checked && wrong.plate ? t("errorPlate") : undefined} />
        <Field label={t("ownSeats")} inputMode="numeric" maxLength={2} disabled={fixed} value={seats} onChange={(e) => setSeats(e.target.value)} error={checked && wrong.seats ? t("errorSeats") : undefined} />
        <Field label={t("ownLuggage")} inputMode="numeric" maxLength={3} value={bags} onChange={(e) => setBags(e.target.value)} error={checked && wrong.bags ? t("errorDigits") : undefined} />
        <Field label={t("ownColour")} maxLength={30} value={colour} onChange={(e) => setColour(e.target.value)} />
      </div>
      <p className="text-sm text-muted">{t("ownSeatsHint")}</p>
      {!fixed && plan && (
        <div className="flex flex-wrap items-start gap-5">
          <fieldset className="flex min-w-0 flex-[1_1_280px] flex-col gap-2">
            <legend className="mb-2 font-semibold">{t("layoutChoose")}</legend>
            {[...templates.map((one) => one.template), "CUSTOM" as const].map((one) => (
              <label key={one} className="flex min-h-14 cursor-pointer items-center gap-3 rounded-xl border border-line px-4 py-2.5 has-checked:border-blue has-checked:bg-blue/5">
                <input type="radio" name="layout" className="size-5 shrink-0" checked={(shown?.template ?? "CUSTOM") === one} onChange={() => setTemplate(one)} />
                <span className="flex min-w-0 flex-col">
                  <span className="font-semibold">{t(templateNames[one][0])}</span>
                  <span className="text-sm text-muted">{t(templateNames[one][1])}</span>
                </span>
              </label>
            ))}
          </fieldset>
          {shown && (
            <div className="flex min-w-0 flex-col gap-2">
              <SeatPlan seats={vanPlan(plan.seats)} title={t(templateNames[plan.template][0])} />
              <p className="text-center text-muted">
                {t("layoutCounts", { open: plan.seats.filter((seat) => seat.kind !== "CLOSED").length, closed: plan.seats.filter((seat) => seat.kind === "CLOSED").length })}
              </p>
            </div>
          )}
        </div>
      )}
      <label className="flex min-h-11 items-center gap-2 self-start font-semibold">
        <input type="checkbox" className="size-5" checked={ac} onChange={(e) => setAc(e.target.checked)} />
        {t("ownAc")}
      </label>
      <details>
        <summary className="min-h-11 cursor-pointer py-2 font-semibold">{t("ownFeatures")}</summary>
        <div className="grid gap-x-4 sm:grid-cols-2 lg:grid-cols-3">
          {catalogue.data.features
            .filter((feature) => feature.valueType === "BOOLEAN" && feature.code !== "AC")
            .map((feature) => (
              <label key={feature.id} className="flex min-h-11 items-center gap-2">
                <input
                  type="checkbox"
                  className="size-5"
                  checked={feature.id in features}
                  onChange={(e) => {
                    const { [feature.id]: _, ...others } = features;
                    setFeatures(e.target.checked ? { ...others, [feature.id]: "true" } : others);
                  }}
                />
                {named(feature)}
              </label>
            ))}
        </div>
      </details>
      <Failure error={save.error} own={errors} />
      <div className="flex flex-wrap gap-3">
        <Button type="submit" disabled={save.isPending}>
          {t("save")}
        </Button>
        {onCancel && (
          <Button variant="outline" onClick={onCancel}>
            {t("ownCancel")}
          </Button>
        )}
      </div>
    </form>
  );
}
