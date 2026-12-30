import { Button } from "@marketplace/design-system";
import { api, Failure, Field, useCatalogue, useChange, type Vehicle, type VehicleInput, Waiting } from "@marketplace/web-core";
import { useState } from "react";
import { useTranslation } from "react-i18next";

const errors = { REGISTRATION_IN_USE: "errorPlateUsed", REGISTRATION_NUMBER_WRONG: "errorPlate", VEHICLE_LOCKED: "errorLocked" } as const;

/** A saved car as input, so that a page can change a part and keep the rest. */
export const inputOf = (car: Vehicle): VehicleInput => ({
  variantId: car.variantId,
  registrationNumber: car.registrationNumber,
  manufactureYear: car.manufactureYear,
  passengerSeats: car.declaredSeats,
  airConditioned: car.airConditioned,
  features: car.features,
  ...(car.luggagePieces !== undefined && { luggagePieces: car.luggagePieces }),
  ...(car.luggageNote && { luggageNote: car.luggageNote }),
  ...(car.colour && { colour: car.colour }),
  ...(car.fuelType && { fuelType: car.fuelType as NonNullable<VehicleInput["fuelType"]> }),
  ...(car.transmission && { transmission: car.transmission as NonNullable<VehicleInput["transmission"]> }),
});

export const saveCar = async (car: Vehicle | undefined, body: VehicleInput) =>
  (await (car ? api.PUT("/api/v1/vehicles/{id}", { params: { path: { id: car.id } }, body }) : api.POST("/api/v1/vehicles", { body }))).data;

/** What is printed on the registration certificate. */
export function CarForm({ car, onDone }: { car?: Vehicle; onDone: (id: string) => void }) {
  const { t } = useTranslation();
  const catalogue = useCatalogue();
  const variants = catalogue.data?.variants ?? [];
  const nameOf = (v: (typeof variants)[number]) => `${v.brandName} ${v.modelName}`;
  const [model, setModel] = useState(car?.title ?? "");
  const [variantId, setVariantId] = useState(car?.variantId ?? "");
  const [year, setYear] = useState(car ? String(car.manufactureYear) : "");
  const [plate, setPlate] = useState(car?.registrationNumber ?? "");
  const [seats, setSeats] = useState(car ? String(car.declaredSeats + 1) : "");
  const [checked, setChecked] = useState(false);
  const save = useChange((body: VehicleInput) => saveCar(car, body));
  if (!catalogue.data) return <Waiting part error={catalogue.error} retry={catalogue.refetch} />;

  const models = [...new Set(variants.map(nameOf))].sort();
  const codes = variants.filter((v) => nameOf(v) === model);
  const whole = (text: string, from: number, to: number) => /^\d+$/.test(text) && Number(text) >= from && Number(text) <= to;
  const wrong = { model: !variantId, year: !whole(year, 1950, new Date().getFullYear() + 1), plate: !plate.trim(), seats: !whole(seats, 2, 61) };
  return (
    <form
      noValidate
      className="flex flex-col gap-4"
      onSubmit={(event) => {
        event.preventDefault();
        setChecked(true);
        if (Object.values(wrong).includes(true)) return;
        // People count the seats of a car with the driver. Everywhere else only passenger seats count.
        const details = { variantId, registrationNumber: plate.trim(), manufactureYear: Number(year), passengerSeats: Number(seats) - 1 };
        save.mutate({ ...(car ? inputOf(car) : { airConditioned: true, features: {} }), ...details }, { onSuccess: (saved) => saved && onDone(saved.id) });
      }}
    >
      <div className="grid gap-4 sm:grid-cols-2">
        <Field label={t("ownModel")} error={checked && !model ? t("errorNeeded") : undefined}>
          {(props) => (
            <select
              {...props}
              value={model}
              onChange={(e) => {
                setModel(e.target.value);
                const left = variants.filter((v) => nameOf(v) === e.target.value);
                setVariantId(left.length === 1 && left[0] ? left[0].id : "");
              }}
            >
              <option value="">{t("ownChoose")}</option>
              {models.map((name) => (
                <option key={name}>{name}</option>
              ))}
            </select>
          )}
        </Field>
        {codes.length > 1 && (
          <Field label={t("ownVariant")} error={checked && wrong.model ? t("errorNeeded") : undefined}>
            {(props) => (
              <select {...props} value={variantId} onChange={(e) => setVariantId(e.target.value)}>
                <option value="">{t("ownChoose")}</option>
                {codes.map((v) => (
                  <option key={v.id} value={v.id}>
                    {[v.modelCode, v.name].filter(Boolean).join(", ")}
                  </option>
                ))}
              </select>
            )}
          </Field>
        )}
        <Field label={t("ownYear")} inputMode="numeric" maxLength={4} value={year} onChange={(e) => setYear(e.target.value)} error={checked && wrong.year ? t("errorYear") : undefined} />
        <Field label={t("ownPlate")} autoComplete="off" maxLength={20} value={plate} onChange={(e) => setPlate(e.target.value)} error={checked && wrong.plate ? t("errorPlate") : undefined} />
        <Field label={t("shareSeats")} inputMode="numeric" maxLength={2} value={seats} onChange={(e) => setSeats(e.target.value)} error={checked && wrong.seats ? t("errorSeats") : undefined} />
      </div>
      <p className="text-sm text-muted">{t("shareSeatsHint")}</p>
      <Failure error={save.error} own={errors} />
      <Button type="submit" className="self-start" disabled={save.isPending}>
        {t("save")}
      </Button>
    </form>
  );
}
