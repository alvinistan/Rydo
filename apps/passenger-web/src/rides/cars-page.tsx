import type { components } from "@marketplace/api-client";
import { Button, Card, cn, Pill } from "@marketplace/design-system";
import { api, Field, hasCode, PlaceField, useDates, useMoney, usePlaceName, Waiting } from "@marketplace/web-core";
import { useQuery } from "@tanstack/react-query";
import { useState } from "react";
import { useTranslation } from "react-i18next";
import { Link, useNavigate, useSearchParams } from "react-router";
import { RouteLine } from "../route-line";
import { readSearch, writeSearch } from "../search";
import { SearchForm, usePlace } from "../search-form";
import { Tick } from "./ride-form";
import { RatingText } from "./reviews";
import { carName, fitsOffer, type Offer, type OfferFilters, rideErrors, wishes } from "./rides";
import { useCarSharingOpen } from "./use-rides";

const noFilters: OfferFilters = { ac: false, negotiable: false, noSmoking: false, bags: 0 };

/** Search for shared cars. Until Car Sharing is open, nobody can search or book here. */
export function CarsPage() {
  const [params] = useSearchParams();
  const { today } = useDates();
  const open = useCarSharingOpen();
  if (open.data === undefined) return <Waiting error={open.error} retry={open.refetch} />;
  if (!open.data) return <Closed />;
  const search = readSearch(params, today);
  const asked = writeSearch(search);
  return (
    <div className="flex flex-col gap-6">
      <SearchForm key={`form ${asked}`} start={search} page="/cars" />
      {search.from && search.to ? <Results key={`${search.from} ${search.to}`} asked={asked} via={params.get("via") ?? ""} /> : <Title />}
    </div>
  );
}

function Title() {
  const { t } = useTranslation();
  return <h1 className="text-2xl font-bold">{t("rideTitle")}</h1>;
}

export function Closed() {
  const { t } = useTranslation();
  return (
    <Card className="flex max-w-xl flex-col items-start gap-3 p-6">
      <h1 className="text-2xl font-bold">{t("rideClosedTitle")}</h1>
      <p className="text-muted">{t("rideClosedHelp")}</p>
      <Button asChild>
        <Link to="/trips">{t("rideVanInstead")}</Link>
      </Button>
      <Link to="/share-your-car" className="inline-flex min-h-11 items-center font-semibold text-blue-dark underline">
        {t("shareCar")}
      </Link>
    </Card>
  );
}

function Results({ asked, via }: { asked: string; via: string }) {
  const { t } = useTranslation();
  const { today, dayOfWeek } = useDates();
  const { name } = usePlaceName();
  const search = readSearch(new URLSearchParams(asked), today);
  const from = usePlace(search.from);
  const to = usePlace(search.to);
  const stop = usePlace(via);
  const go = useNavigate();
  const query = { from: search.from, to: search.to, ...(via && { via }), passengers: search.people };
  const [filters, setFilters] = useState(noFilters);
  const { data, error, isFetching, refetch } = useQuery({
    queryKey: ["search-cars", asked, via],
    queryFn: async ({ signal }) =>
      (await api.GET("/api/v1/car-sharing/trips", { params: { query: { ...query, date: search.date } }, signal })).data ?? [],
    retry: false,
  });
  const days = useQuery({
    queryKey: ["search-car-days", search.from, search.to, via, search.people],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/car-sharing/trip-days", { params: { query: { ...query, date: today } }, signal })).data ?? [],
    retry: false,
  });
  const shown = data?.filter((offer) => fitsOffer(offer, filters));
  if (error && hasCode(error, "CAR_SHARING_CLOSED")) return <Closed />;
  return (
    <div className="flex flex-col gap-4">
      <h1 className="text-2xl font-bold">
        {from && to ? t("findTitle", { from: name(from), to: name(to) }) : t("goCar")}
        <span className="block text-base font-normal text-muted">{dayOfWeek(search.date)}</span>
      </h1>
      <Days days={days.data ?? []} chosen={search.date} link={(date) => `/cars?${writeSearch({ ...search, date })}${via && `&via=${via}`}`} />
      <div className="flex flex-wrap items-end gap-3">
        <div className="w-full max-w-xs">
          <PlaceField label={t("rideVia")} value={stop} onChange={(place) => void go(`/cars?${asked}${place ? `&via=${place.id}` : ""}`)} />
        </div>
        {via && (
          <Button asChild variant="outline">
            <Link to={`/cars?${asked}`}>{t("rideViaRemove")}</Link>
          </Button>
        )}
      </div>
      {!data || !shown ? (
        <Waiting part error={isFetching ? undefined : error} retry={refetch} own={rideErrors} />
      ) : (
        <>
          {data.length > 0 && (
            <fieldset className="flex flex-wrap items-center gap-x-6">
              <legend className="sr-only">{t("findFilters")}</legend>
              <Tick label={t("findAc")} on={filters.ac} onChange={(ac) => setFilters({ ...filters, ac })} />
              <Tick label={t("rideOffers")} on={filters.negotiable} onChange={(negotiable) => setFilters({ ...filters, negotiable })} />
              <Tick label={t("rideNoSmoking")} on={filters.noSmoking} onChange={(noSmoking) => setFilters({ ...filters, noSmoking })} />
              <Field
                label={t("rideBagsNeeded")}
                type="number"
                inputMode="numeric"
                min={0}
                max={9}
                value={filters.bags}
                onChange={(event) => setFilters({ ...filters, bags: Math.max(0, Math.trunc(Number(event.target.value))) || 0 })}
              />
            </fieldset>
          )}
          <p role="status" className="text-muted">
            {shown.length > 0 ? t("rideCount", { people: search.people, count: shown.length }) : t(data.length > 0 ? "rideNoneFiltered" : "rideNoneFound")}
          </p>
          {data.length === 0 && <p>{t("rideNoneHelp")}</p>}
          <ul className="flex flex-col gap-3">
            {shown.map((offer) => (
              <li key={offer.id}>
                <OfferCard offer={offer} asked={asked} />
              </li>
            ))}
          </ul>
        </>
      )}
    </div>
  );
}

/** Other days may be cheaper. */
function Days({ days, chosen, link }: { days: components["schemas"]["CarTripDay"][]; chosen: string; link: (date: string) => string }) {
  const { t } = useTranslation();
  const { dayOfWeek } = useDates();
  const money = useMoney();
  if (days.length === 0) return null;
  return (
    <nav aria-label={t("rideDays")}>
      <ul className="flex gap-3 overflow-x-auto pb-2">
        {days.map(({ date, cars, lowestPrice }) => (
          <li key={date} className="shrink-0">
            <Link
              to={link(date)}
              aria-current={date === chosen ? "date" : undefined}
              className={cn("flex flex-col rounded-2xl border bg-surface px-4 py-3 hover:border-blue", date === chosen ? "border-2 border-blue" : "border-line")}
            >
              <span className="font-semibold">{dayOfWeek(date)}</span>
              <span className="text-sm text-muted">{t("rideDayCars", { count: cars })}</span>
              <span className="text-sm">{t("rideDayFrom", { price: money(lowestPrice) })}</span>
            </Link>
          </li>
        ))}
      </ul>
    </nav>
  );
}

function OfferCard({ offer, asked }: { offer: Offer; asked: string }) {
  const { t } = useTranslation();
  const money = useMoney();
  return (
    <Link to={`/cars/${offer.id}?${asked}&on=${offer.pickup.id}&off=${offer.dropoff.id}`} className="flex flex-wrap gap-x-6 gap-y-4 rounded-2xl border border-line bg-surface p-5 hover:border-blue">
      <div className="min-w-0 flex-[2_1_15rem]">
        <RouteLine on={offer.pickup} off={offer.dropoff} />
      </div>
      <div className="flex min-w-0 flex-[1_1_11rem] flex-col items-start gap-1">
        <span className="font-semibold">{carName(offer)}</span>
        <span className="text-sm">
          {offer.owner} · <RatingText rating={offer.rating} />
        </span>
        <span className="text-sm">{[t(offer.airConditioned ? "findAc" : "findNoAc"), ...offer.wishes.map((wish) => t(wishes[wish]))].join(" · ")}</span>
        <Pill tone="good">{t("findVerified")}</Pill>
      </div>
      <div className="flex flex-[1_1_8rem] flex-col items-start gap-1 sm:items-end">
        <span className="text-xl font-bold">{money(offer.seatPrice)}</span>
        <span className="text-sm text-muted">{t("findPerSeat")}</span>
        <span className="text-sm font-semibold text-green-text">{t("rideSeatsLeft", { free: offer.freeSeats, count: offer.seats })}</span>
        {offer.negotiable && <Pill tone="plain">{t("rideOffers")}</Pill>}
      </div>
    </Link>
  );
}
