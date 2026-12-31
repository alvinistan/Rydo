import { Button, Card, cn, Pill } from "@marketplace/design-system";
import { api, Failure, useDates, useMoney, usePlaceName, Waiting } from "@marketplace/web-core";
import { useQuery } from "@tanstack/react-query";
import { type ReactNode, useState } from "react";
import { useTranslation } from "react-i18next";
import { Link, useSearchParams } from "react-router";
import type { Offer } from "./api";
import { useRated } from "./ratings";
import { RouteLine } from "./route-line";
import { SearchForm, usePlace } from "./search-form";
import { type Filters, fits, isHighRoof, noFilters, readSearch, toggle, writeSearch } from "./search";

export function ResultsPage() {
  const [params] = useSearchParams();
  const { today } = useDates();
  const search = readSearch(params, today);
  const asked = writeSearch(search);
  const ready = search.from !== "" && search.to !== "";
  return (
    <div className="flex flex-col gap-6">
      {/* A new search starts the form and the filters again. */}
      <SearchForm key={`form ${asked}`} start={search} />
      {ready && <Results key={asked} asked={asked} />}
    </div>
  );
}

function Results({ asked }: { asked: string }) {
  const { t } = useTranslation();
  const { today, dayOfWeek } = useDates();
  const { name } = usePlaceName();
  const search = readSearch(new URLSearchParams(asked), today);
  const from = usePlace(search.from);
  const to = usePlace(search.to);
  const [filters, setFilters] = useState(noFilters);
  const { data, error, isFetching, refetch } = useQuery({
    queryKey: ["search", asked],
    queryFn: async ({ signal }) =>
      (await api.GET("/api/v1/trips/search", { params: { query: { from: search.from, to: search.to, date: search.date, passengers: search.people } }, signal })).data ?? [],
    retry: false,
  });
  // Full vans for one group have their own section.
  const offers = data?.filter((offer) => offer.seatPrice !== undefined && offer.freeSeats >= search.people);
  const shown = offers?.filter((offer) => fits(offer, filters));
  return (
    <div className="flex flex-col gap-4">
      <h1 className="text-2xl font-bold">
        {from && to ? t("findTitle", { from: name(from), to: name(to) }) : t("goSeats")}
        <span className="block text-base font-normal text-muted">{dayOfWeek(search.date)}</span>
      </h1>
      {!offers || !shown ? (
        error && !isFetching ? <Waiting part error={error} retry={refetch} own={{ SAME_PLACE: "goPlaces" }} /> : <Waiting part retry={refetch} />
      ) : (
        <div className="flex flex-col gap-5 lg:flex-row lg:items-start">
          {offers.length > 0 && <FilterPanel offers={offers} filters={filters} onChange={setFilters} />}
          <div className="flex min-w-0 flex-1 flex-col gap-3">
            <p role="status" className="text-muted">
              {shown.length > 0 ? t("findCount", { people: search.people, count: shown.length }) : t(offers.length > 0 ? "findNoneFiltered" : "findNone")}
            </p>
            {offers.length === 0 && <p>{t("findNoneHelp")}</p>}
            {offers.length > 0 && shown.length === 0 && (
              <Button variant="outline" className="self-start" onClick={() => setFilters(noFilters)}>
                {t("findClear")}
              </Button>
            )}
            <ul className="flex flex-col gap-3">
              {shown.map((offer) => (
                <li key={offer.id}>
                  <OfferCard offer={offer} asked={asked} />
                </li>
              ))}
            </ul>
          </div>
        </div>
      )}
    </div>
  );
}

function OfferCard({ offer, asked }: { offer: Offer; asked: string }) {
  const rated = useRated();
  const { t } = useTranslation();
  const money = useMoney();
  return (
    <Link to={`/trips/${offer.id}?${asked}&on=${offer.pickup.id}&off=${offer.dropoff.id}`} className="flex flex-wrap gap-x-6 gap-y-4 rounded-2xl border border-line bg-surface p-5 hover:border-blue">
      <div className="min-w-0 flex-[2_1_15rem]">
        <RouteLine on={offer.pickup} off={offer.dropoff} />
      </div>
      <div className="flex min-w-0 flex-[1_1_11rem] flex-col items-start gap-1">
        <span className="font-semibold">{offer.vehicle}</span>
        <span className="text-sm text-muted">{rated(offer.company, offer.rating)}</span>
        <span className="text-sm">{[t(offer.airConditioned ? "findAc" : "findNoAc"), t(offer.product === "SCHEDULED" ? "findDaily" : "findReturn")].join(" · ")}</span>
        <Pill tone="good">{t("findVerified")}</Pill>
      </div>
      <div className="flex flex-[1_1_8rem] flex-col sm:text-right">
        <span className="text-xl font-bold">{money(offer.seatPrice ?? 0)}</span>
        <span className="text-sm text-muted">{t("findPerSeat")}</span>
        <span className="text-sm font-semibold text-green-text">{t("findSeatsLeft", { count: offer.freeSeats })}</span>
      </div>
    </Link>
  );
}

/** Only choices that make a difference between the vans that were found. */
function FilterPanel({ offers, filters, onChange }: { offers: Offer[]; filters: Filters; onChange: (filters: Filters) => void }) {
  const { t, i18n } = useTranslation();
  const [open, setOpen] = useState(false);
  const own = (item: { name: string; nameTa?: string; nameSi?: string }) => (i18n.language === "ta" ? item.nameTa : i18n.language === "si" ? item.nameSi : undefined) ?? item.name;
  const catalogue = useQuery({
    queryKey: ["catalogue"],
    queryFn: async ({ signal }) => {
      const [categories, features] = await Promise.all([api.GET("/api/v1/vehicle-catalogue/categories", { signal }), api.GET("/api/v1/vehicle-catalogue/features", { signal })]);
      return { categories: categories.data ?? [], features: features.data ?? [] };
    },
    staleTime: 60 * 60_000,
  });
  const categories = (catalogue.data?.categories ?? []).filter((category) => offers.some((offer) => offer.categoryId === category.id));
  const features = (catalogue.data?.features ?? []).filter((feature) => offers.some((offer) => offer.features.includes(feature.id)));
  return (
    <Card className="flex flex-col gap-4 p-5 lg:w-64 lg:shrink-0">
      <h2 className="text-lg font-bold">
        <button type="button" aria-expanded={open} onClick={() => setOpen(!open)} className="min-h-11 w-full cursor-pointer text-left lg:pointer-events-none lg:min-h-0">
          {t("findFilters")}
        </button>
      </h2>
      <div className={cn("flex-col gap-4 lg:flex", open ? "flex" : "hidden")}>
        <Group title={t("findKind")}>
          <Tick label={t("findReturn")} on={filters.products.includes("RETURN_TRIP")} onChange={() => onChange({ ...filters, products: toggle(filters.products, "RETURN_TRIP") })} />
          <Tick label={t("findDaily")} on={filters.products.includes("SCHEDULED")} onChange={() => onChange({ ...filters, products: toggle(filters.products, "SCHEDULED") })} />
        </Group>
        <Group title={t("findAir")}>
          <Tick label={t("findAc")} on={filters.ac.includes(true)} onChange={() => onChange({ ...filters, ac: toggle(filters.ac, true) })} />
          <Tick label={t("findNoAc")} on={filters.ac.includes(false)} onChange={() => onChange({ ...filters, ac: toggle(filters.ac, false) })} />
        </Group>
        {categories.length > 0 && (
          <Group title={t("findSize")}>
            {categories.map((category) => (
              <Tick
                key={category.id}
                label={`${own(category)}, ${category.minPassengerSeats}–${category.maxPassengerSeats}`}
                on={filters.categories.includes(category.id)}
                onChange={() => onChange({ ...filters, categories: toggle(filters.categories, category.id) })}
              />
            ))}
          </Group>
        )}
        {(features.length > 0 || offers.some(isHighRoof)) && (
          <Group title={t("findComfort")}>
            {offers.some(isHighRoof) && <Tick label={t("findHighRoof")} on={filters.highRoof} onChange={() => onChange({ ...filters, highRoof: !filters.highRoof })} />}
            {features.map((feature) => (
              <Tick key={feature.id} label={own(feature)} on={filters.features.includes(feature.id)} onChange={() => onChange({ ...filters, features: toggle(filters.features, feature.id) })} />
            ))}
          </Group>
        )}
        <Failure error={catalogue.error} />
      </div>
    </Card>
  );
}

function Group({ title, children }: { title: string; children: ReactNode }) {
  return (
    <fieldset className="flex flex-col">
      <legend className="text-sm font-semibold">{title}</legend>
      {children}
    </fieldset>
  );
}

function Tick({ label, on, onChange }: { label: string; on: boolean; onChange: () => void }) {
  return (
    <label className="flex min-h-11 cursor-pointer items-center gap-2 lg:min-h-9">
      <input type="checkbox" checked={on} onChange={onChange} className="size-5 shrink-0 accent-blue" />
      {label}
    </label>
  );
}
