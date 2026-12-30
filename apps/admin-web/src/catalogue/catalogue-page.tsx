import { ApiError } from "@marketplace/api-client";
import { Button, Card, cn, inputStyle, MessagePage, Status } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { type ReactNode, useId, useState } from "react";
import { useTranslation } from "react-i18next";
import { useSearchParams } from "react-router";
import { type Catalogue, type Model, useCatalogue, type Variant } from "./api";
import { EntryDialog } from "./entry-dialog";
import { type Editing, groups, valueTypes } from "./forms";
import { filterModels } from "./search";

const sections = {
  models: "catalogueModels",
  brands: "catalogueBrands",
  categories: "catalogueCategories",
  features: "catalogueFeatures",
} as const satisfies Record<string, MessageKey>;
type Section = keyof typeof sections;

export function CataloguePage() {
  const { t } = useTranslation();
  const { data, error, isPending, refetch } = useCatalogue();
  const [address, setAddress] = useSearchParams();
  const [editing, setEditing] = useState<Editing>();
  const [saved, setSaved] = useState(false);

  if (isPending) return <MessagePage title={t("loading")} />;
  if (!data) {
    const refused = error instanceof ApiError && (error.status === 401 || error.status === 403);
    return (
      <MessagePage title={t(refused ? "errorAdminOnlyTitle" : "errorTitle")}>
        <p className="text-muted">{t(refused ? "errorAdminOnly" : "errorBody")}</p>
        <Button onClick={() => void refetch()}>{t("tryAgain")}</Button>
      </MessagePage>
    );
  }

  const asked = address.get("part") ?? "models";
  const section: Section = asked in sections ? (asked as Section) : "models";
  const edit = (next: Editing) => {
    setSaved(false);
    setEditing(next);
  };

  return (
    <div className="flex flex-col gap-5">
      <div className="flex flex-wrap items-center gap-x-6">
        <h1 className="text-2xl font-bold">{t("adminCatalogue")}</h1>
        <div aria-live="polite">{saved && <Status tone="success">{t("savedMessage")}</Status>}</div>
      </div>
      <nav aria-label={t("catalogueSections")}>
        <ul className="flex flex-wrap gap-2">
          {Object.entries(sections).map(([key, label]) => (
            <li key={key}>
              <Button
                variant={key === section ? "primary" : "outline"}
                aria-current={key === section ? "page" : undefined}
                onClick={() => setAddress(key === "models" ? {} : { part: key })}
              >
                {t(label)}
              </Button>
            </li>
          ))}
        </ul>
      </nav>
      {section === "models" && <Models catalogue={data} edit={edit} />}
      {section === "brands" && <Brands catalogue={data} edit={edit} />}
      {section === "categories" && <Categories catalogue={data} edit={edit} />}
      {section === "features" && <Features catalogue={data} edit={edit} />}
      {editing && (
        <EntryDialog
          editing={editing}
          catalogue={data}
          onClose={() => setEditing(undefined)}
          onSaved={() => {
            setEditing(undefined);
            setSaved(true);
          }}
        />
      )}
    </div>
  );
}

interface SectionProps {
  catalogue: Catalogue;
  edit: (editing: Editing) => void;
}

function Models({ catalogue, edit }: SectionProps) {
  const { t } = useTranslation();
  const [words, setWords] = useState("");
  const [brandId, setBrandId] = useState("");
  const searchId = useId();
  const brandFieldId = useId();
  const found = filterModels(catalogue, words, brandId);

  return (
    <>
      <div className="flex flex-wrap items-end gap-3">
        <div className="flex flex-[2_1_15rem] flex-col gap-1.5">
          <label htmlFor={searchId} className="text-sm font-semibold">
            {t("catalogueSearch")}
          </label>
          <input id={searchId} type="search" value={words} onChange={(e) => setWords(e.target.value)} className={inputStyle} />
        </div>
        <div className="flex flex-[1_1_11rem] flex-col gap-1.5">
          <label htmlFor={brandFieldId} className="text-sm font-semibold">
            {t("catalogueBrand")}
          </label>
          <select id={brandFieldId} value={brandId} onChange={(e) => setBrandId(e.target.value)} className={inputStyle}>
            <option value="">{t("catalogueAllBrands")}</option>
            {catalogue.brands.map((brand) => (
              <option key={brand.id} value={brand.id}>
                {brand.name}
              </option>
            ))}
          </select>
        </div>
        <Button variant="outline" onClick={() => edit({ kind: "model" })}>
          {t("catalogueAddModel")}
        </Button>
        <Button onClick={() => edit({ kind: "variant" })}>{t("catalogueAddVariant")}</Button>
      </div>
      <Card className="p-5">{t("catalogueSeatsNote")}</Card>
      {found.length === 0 && <Card>{t("catalogueNothingFound")}</Card>}
      {found.map(({ model, variants }) => (
        <ModelPanel key={model.id} model={model} variants={variants} edit={edit} />
      ))}
    </>
  );
}

function ModelPanel({ model, variants, edit }: { model: Model; variants: Variant[]; edit: SectionProps["edit"] }) {
  const { t } = useTranslation();
  const title = `${model.brandName} ${model.name}`;
  const seats = (variant: Variant) =>
    variant.referencePassengerSeats !== undefined
      ? t("seatsReference", { count: variant.referencePassengerSeats })
      : t(variant.capacityStatus === "REQUIRES_VERIFICATION" ? "seatsToCheck" : "seatsUnknown");
  return (
    <Panel
      title={title}
      note={[model.aliases.join(", "), model.active ? "" : t("statusOff")].filter(Boolean).join(" · ")}
      action={<EditButton name={title} onClick={() => edit({ kind: "model", entry: model })} />}
    >
      <Table
        head={["modelCode", "variantName", "passengerSeats", "fieldActive"]}
        rows={variants.map((variant) => ({
          key: variant.id,
          cells: [
            variant.modelCode ? (
              <>
                <span className="font-semibold">{variant.modelCode}</span>{" "}
                <span className="text-sm text-muted">{t(variant.codeVerified ? "codeConfirmed" : "codeNotConfirmed")}</span>
              </>
            ) : (
              <span className="text-muted">{t("noCode")}</span>
            ),
            variant.name,
            seats(variant),
            <InUse key="active" active={variant.active} />,
          ],
          edit: (
            <EditButton
              name={[title, variant.modelCode, variant.name].filter(Boolean).join(" ")}
              onClick={() => edit({ kind: "variant", entry: variant })}
            />
          ),
        }))}
      />
    </Panel>
  );
}

function Brands({ catalogue, edit }: SectionProps) {
  const { t } = useTranslation();
  return (
    <Panel title={t("catalogueBrands")} action={<Button onClick={() => edit({ kind: "brand" })}>{t("catalogueAddBrand")}</Button>}>
      <Table
        head={["catalogueBrand", "fieldActive"]}
        rows={catalogue.brands.map((brand) => ({
          key: brand.id,
          cells: [<span key="name" className="font-semibold">{brand.name}</span>, <InUse key="active" active={brand.active} />],
          edit: <EditButton name={brand.name} onClick={() => edit({ kind: "brand", entry: brand })} />,
        }))}
      />
    </Panel>
  );
}

function Categories({ catalogue, edit }: SectionProps) {
  const { t } = useTranslation();
  const name = useLocalName();
  return (
    <Panel
      title={t("catalogueCategories")}
      action={<Button onClick={() => edit({ kind: "category" })}>{t("catalogueAddCategory")}</Button>}
    >
      <Table
        head={["fieldName", "passengerSeats", "fieldActive"]}
        rows={catalogue.categories.map((category) => ({
          key: category.id,
          cells: [
            <span key="name" className="font-semibold">{name(category)}</span>,
            `${category.minPassengerSeats}–${category.maxPassengerSeats}`,
            <InUse key="active" active={category.active} />,
          ],
          edit: <EditButton name={name(category)} onClick={() => edit({ kind: "category", entry: category })} />,
        }))}
      />
    </Panel>
  );
}

function Features({ catalogue, edit }: SectionProps) {
  const { t } = useTranslation();
  const name = useLocalName();
  return (
    <Panel
      title={t("catalogueFeatures")}
      action={<Button onClick={() => edit({ kind: "feature" })}>{t("catalogueAddFeature")}</Button>}
    >
      <Table
        head={["fieldName", "fieldGroup", "fieldValueType", "fieldActive"]}
        rows={catalogue.features.map((feature) => ({
          key: feature.id,
          cells: [
            <span key="name" className="font-semibold">{name(feature)}</span>,
            t(groups[feature.group]),
            t(valueTypes[feature.valueType]),
            <InUse key="active" active={feature.active} />,
          ],
          edit: <EditButton name={name(feature)} onClick={() => edit({ kind: "feature", entry: feature })} />,
        }))}
      />
    </Panel>
  );
}

/** Entries without a translation are shown in English. */
function useLocalName() {
  const { i18n } = useTranslation();
  return (entry: { name: string; nameTa?: string; nameSi?: string }) =>
    (i18n.language === "ta" ? entry.nameTa : i18n.language === "si" ? entry.nameSi : undefined) ?? entry.name;
}

function Panel({ title, note, action, children }: { title: string; note?: string; action: ReactNode; children: ReactNode }) {
  return (
    <Card className="overflow-hidden p-0">
      <div className="flex flex-wrap items-center justify-between gap-2 border-b border-line px-4 py-3">
        <div>
          <h2 className="text-lg font-bold">{title}</h2>
          {note && <p className="text-sm text-muted">{note}</p>}
        </div>
        {action}
      </div>
      {children}
    </Card>
  );
}

interface Row {
  key: string;
  cells: ReactNode[];
  edit: ReactNode;
}

function Table({ head, rows }: { head: MessageKey[]; rows: Row[] }) {
  const { t } = useTranslation();
  const cell = "border-b border-line px-4 py-2 text-left align-middle";
  return (
    <div className="relative overflow-x-auto">
      <table className="w-full min-w-2xl table-fixed border-collapse">
        <thead className="bg-canvas text-sm text-muted">
          <tr>
            {head.map((label) => (
              <th key={label} scope="col" className={cn(cell, "font-semibold")}>
                {t(label)}
              </th>
            ))}
            <th scope="col" className={cn(cell, "w-32")}>
              <span className="sr-only">{t("actionEdit")}</span>
            </th>
          </tr>
        </thead>
        <tbody>
          {rows.map((row) => (
            <tr key={row.key}>
              {row.cells.map((content, index) => (
                <td key={head[index]} className={cell}>
                  {content}
                </td>
              ))}
              <td className={cn(cell, "text-right")}>{row.edit}</td>
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  );
}

function EditButton({ name, onClick }: { name: string; onClick: () => void }) {
  const { t } = useTranslation();
  return (
    <button
      type="button"
      onClick={onClick}
      aria-label={`${t("actionEdit")}: ${name}`}
      className="min-h-11 cursor-pointer px-2 font-medium text-blue-dark underline"
    >
      {t("actionEdit")}
    </button>
  );
}

function InUse({ active }: { active: boolean }) {
  const { t } = useTranslation();
  return <span className={active ? "text-green-text" : "font-semibold text-orange-text"}>{t(active ? "statusInUse" : "statusOff")}</span>;
}
