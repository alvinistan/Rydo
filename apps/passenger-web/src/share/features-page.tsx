import { Button, Panel } from "@marketplace/design-system";
import { Failure, Field, useCatalogue, useChange, type Vehicle, type VehicleInput, Waiting } from "@marketplace/web-core";
import { useState } from "react";
import { useTranslation } from "react-i18next";
import { useNavigate, useParams } from "react-router";
import { inputOf, saveCar } from "./car-form";
import { carComplete, missingParts, type Registration, toSend } from "./registration";
import { StepPage } from "./steps";
import { useRegistration, useSend } from "./use-registration";

/** Shown for cars. Vans have more, on the company website. */
const SHOWN = ["ADJUSTABLE_SEATS", "RECLINING_SEATS", "USB_CHARGING", "TYPE_C_CHARGING", "MUSIC_SYSTEM", "AIRBAGS"];
const partNames = { about: "shareAbout", licence: "shareDrivingLicence", bank: "ownBank" } as const;

export function FeaturesPage() {
  const { id = "" } = useParams();
  const { data, error, retry } = useRegistration();
  const catalogue = useCatalogue();
  if (!data || !catalogue.data) return <Waiting error={error ?? catalogue.error} retry={() => Promise.all([retry(), catalogue.refetch()])} />;
  const car = data.vehicles.find((v) => v.id === id);
  if (!car) return <Waiting error={new Error("no such car")} retry={retry} />;
  return <Form key={car.id} car={car} registration={data} features={catalogue.data.features} />;
}

type Feature = NonNullable<ReturnType<typeof useCatalogue>["data"]>["features"][number];

function Form({ car, registration, features }: { car: Vehicle; registration: Registration; features: Feature[] }) {
  const { t, i18n } = useTranslation();
  const navigate = useNavigate();
  const [ac, setAc] = useState(car.airConditioned);
  const [chosen, setChosen] = useState<Record<string, string>>(car.features);
  const [gears, setGears] = useState(car.transmission ?? "");
  const [bags, setBags] = useState(car.luggagePieces === undefined ? "" : String(car.luggagePieces));
  const [checked, setChecked] = useState(false);
  const locked = car.verificationStatus === "PENDING" || car.operatingStatus === "SUSPENDED";
  const wrong = bags !== "" && !/^\d{1,2}$/.test(bags);
  const save = useChange((body: VehicleInput) => saveCar(car, body));
  const send = useSend();
  const sends = toSend(registration, car).length > 0;
  const missing = [...missingParts(registration).map((part) => t(partNames[part])), ...(carComplete(car) ? [] : [t("shareCarPapers")])];
  const finish = async () => {
    const { luggagePieces: _bags, transmission: _gears, ...rest } = inputOf(car);
    if (!locked) {
      await save.mutateAsync({
        ...rest,
        airConditioned: ac,
        features: chosen,
        ...(gears && { transmission: gears as NonNullable<VehicleInput["transmission"]> }),
        ...(bags !== "" && { luggagePieces: Number(bags) }),
      });
    }
    if (sends) await send.mutateAsync({ registration, car });
    await navigate("/share-your-car");
  };
  return (
    <StepPage step={4} title="shareFeatures">
      <Panel title={`${car.title}, ${car.registrationNumber}`}>
        <form
          noValidate
          className="flex flex-col gap-4"
          onSubmit={(event) => {
            event.preventDefault();
            setChecked(true);
            // The errors are shown below the form.
            if (!wrong) finish().catch(() => undefined);
          }}
        >
          <fieldset disabled={locked} className="grid gap-x-4 sm:grid-cols-2">
            <legend className="sr-only">{t("ownFeatures")}</legend>
            <label className="flex min-h-11 items-center gap-3 font-semibold">
              <input type="checkbox" className="size-5" checked={ac} onChange={(e) => setAc(e.target.checked)} />
              {t("ownAc")}
            </label>
            {features
              .filter((feature) => SHOWN.includes(feature.code))
              .map((feature) => (
                <label key={feature.id} className="flex min-h-11 items-center gap-3 font-semibold">
                  <input
                    type="checkbox"
                    className="size-5"
                    checked={feature.id in chosen}
                    onChange={(e) => {
                      const { [feature.id]: _, ...others } = chosen;
                      setChosen(e.target.checked ? { ...others, [feature.id]: "true" } : others);
                    }}
                  />
                  {(i18n.language === "ta" ? feature.nameTa : i18n.language === "si" ? feature.nameSi : undefined) ?? feature.name}
                </label>
              ))}
          </fieldset>
          <div className="grid gap-4 sm:grid-cols-2">
            <Field label={t("shareGears")}>
              {(props) => (
                <select {...props} disabled={locked} value={gears} onChange={(e) => setGears(e.target.value)}>
                  <option value="">{t("ownChoose")}</option>
                  <option value="AUTOMATIC">{t("shareAutomatic")}</option>
                  <option value="MANUAL">{t("shareManual")}</option>
                </select>
              )}
            </Field>
            <Field label={t("ownLuggage")} inputMode="numeric" maxLength={2} disabled={locked} value={bags} onChange={(e) => setBags(e.target.value)} error={checked && wrong ? t("errorDigits") : undefined} />
          </div>
          {missing.length > 0 && <p className="text-muted">{t("shareStillNeeded", { parts: missing.join(", ") })}</p>}
          <Failure error={save.error ?? send.error} own={{ VEHICLE_LOCKED: "errorLocked" }} />
          {(sends || !locked) && (
            <Button type="submit" className="self-start" disabled={save.isPending || send.isPending}>
              {t(sends ? "sendForCheck" : "save")}
            </Button>
          )}
        </form>
      </Panel>
    </StepPage>
  );
}
