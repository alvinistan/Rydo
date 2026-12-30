import { Button } from "@marketplace/design-system";
import { Failure, Field } from "@marketplace/web-core";
import { useEffect, useId, useRef, useState } from "react";
import { useTranslation } from "react-i18next";
import { type Place, type Places, useSavePlace } from "./api";
import { kinds, placeErrors, toCheck } from "./names";
import { parsePosition } from "./position";

interface PlaceDialogProps {
  place: Place | undefined;
  areas: Places["areas"];
  onClose: () => void;
  onSaved: () => void;
}

export function PlaceDialog({ place, areas, onClose, onSaved }: PlaceDialogProps) {
  const { t } = useTranslation();
  const dialog = useRef<HTMLDialogElement>(null);
  const titleId = useId();
  const save = useSavePlace(place?.id);
  const [type, setType] = useState<Place["type"]>(place?.type ?? "TOWN");
  const [parentId, setParentId] = useState(place?.parentId ?? "");
  const [nameEn, setNameEn] = useState(place?.nameEn ?? "");
  const [nameTa, setNameTa] = useState(place?.nameTa ?? "");
  const [nameSi, setNameSi] = useState(place?.nameSi ?? "");
  const [aliases, setAliases] = useState(place?.aliases ?? "");
  const [position, setPosition] = useState(place ? `${place.latitude}, ${place.longitude}` : "");
  const [positionChecked, setPositionChecked] = useState(false);
  const [featured, setFeatured] = useState(place?.featured ?? false);
  const [active, setActive] = useState(place?.active ?? true);
  const [checked, setChecked] = useState(false);
  const found = parsePosition(position);

  useEffect(() => dialog.current?.showModal(), []);

  const districts = areas.filter((area) => area.type === "DISTRICT");
  const towns = areas.filter((area) => area.type === "TOWN");
  const options = (list: Places["areas"]) =>
    list.map((area) => (
      <option key={area.id} value={area.id}>
        {area.name}
      </option>
    ));

  return (
    <dialog
      ref={dialog}
      aria-labelledby={titleId}
      onClose={onClose}
      className="m-auto w-[min(36rem,calc(100vw-2rem))] rounded-2xl border border-line bg-surface p-0 text-navy backdrop:bg-navy/50"
    >
      <form
        noValidate
        className="flex flex-col gap-4 p-6"
        onSubmit={(event) => {
          event.preventDefault();
          setChecked(true);
          if (!nameEn.trim() || !parentId || !found) return;
          const body = { type, parentId, nameEn: nameEn.trim(), nameTa, nameSi, aliases, ...found, positionChecked, featured, active };
          save.mutate(body, { onSuccess: onSaved });
        }}
      >
        <h2 id={titleId} className="text-xl font-semibold">
          {place ? place.nameEn : t("placeAdd")}
        </h2>
        <Field label={t("placeKind")}>
          {(props) => (
            <select {...props} disabled={place !== undefined} value={type} onChange={(e) => { setType(e.target.value as Place["type"]); setParentId(""); }}>
              {Object.entries(kinds)
                .filter(([kind]) => kind !== "STOP" || place?.type === "STOP")
                .map(([kind, label]) => (
                  <option key={kind} value={kind}>
                    {t(label)}
                  </option>
                ))}
            </select>
          )}
        </Field>
        <Field label={t("placeArea")} error={checked && !parentId ? t("errorPlaceArea") : undefined}>
          {(props) => (
            <select {...props} value={parentId} onChange={(e) => setParentId(e.target.value)}>
              <option value="">{t("notChosen")}</option>
              {type !== "TOWN" && <optgroup label={t("placeTowns")}>{options(towns)}</optgroup>}
              <optgroup label={t("placeDistricts")}>{options(districts)}</optgroup>
            </select>
          )}
        </Field>
        <Field label={t("fieldName")} maxLength={100} value={nameEn} onChange={(e) => setNameEn(e.target.value)} error={checked && !nameEn.trim() ? t("errorPlaceName") : undefined} />
        <Field label={t("fieldNameTa")} lang="ta" maxLength={100} value={nameTa} onChange={(e) => setNameTa(e.target.value)} />
        <Field label={t("fieldNameSi")} lang="si" maxLength={100} value={nameSi} onChange={(e) => setNameSi(e.target.value)} />
        <Field label={t("fieldAliases")} maxLength={200} value={aliases} onChange={(e) => setAliases(e.target.value)} />
        <Field label={t("placePosition")} placeholder="9.6684, 80.0074" value={position} onChange={(e) => setPosition(e.target.value)} error={checked && !found ? t("errorPosition") : undefined} />
        <p className="text-sm text-muted">{t("placePositionHelp")}</p>
        {place && toCheck(place) && <Check label={t("placePositionRight")} value={positionChecked} change={setPositionChecked} />}
        {type !== "STOP" && <Check label={t("placeFeatured")} value={featured} change={setFeatured} />}
        <Check label={t("fieldActive")} value={active} change={setActive} />
        <Failure error={save.error} own={placeErrors} />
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

function Check({ label, value, change }: { label: string; value: boolean; change: (value: boolean) => void }) {
  return (
    <label className="flex min-h-11 items-center gap-3 font-medium">
      <input type="checkbox" className="size-5 accent-blue" checked={value} onChange={(e) => change(e.target.checked)} />
      {label}
    </label>
  );
}
