import { Button, Card, Pill } from "@marketplace/design-system";
import { api, useDates, useMoney, usePlaceName, Waiting } from "@marketplace/web-core";
import { useQuery } from "@tanstack/react-query";
import { useTranslation } from "react-i18next";
import { Link, useSearchParams } from "react-router";
import type { Offer } from "../api";
import { useRated } from "../ratings";
import { RouteLine } from "../route-line";
import { readSearch, writeSearch } from "../search";
import { SearchForm, usePlace } from "../search-form";

/** Whole vans with a fixed price. Whoever needs something else asks the owners. */
export function VanListPage() {
  const [params] = useSearchParams();
  const { today } = useDates();
  const { t } = useTranslation();
  const search = readSearch(params, today);
  const asked = writeSearch(search);
  const ready = search.from !== "" && search.to !== "";
  return (
    <div className="flex flex-col gap-6">
      {!ready && <h1 className="text-2xl font-bold">{t("goVan")}</h1>}
      <SearchForm key={asked} start={search} page="/full-van" />
      {ready ? <Vans key={`vans ${asked}`} asked={asked} /> : <AskCard asked={asked} />}
    </div>
  );
}

function Vans({ asked }: { asked: string }) {
  const { t } = useTranslation();
  const { today, dayOfWeek } = useDates();
  const { name } = usePlaceName();
  const search = readSearch(new URLSearchParams(asked), today);
  const from = usePlace(search.from);
  const to = usePlace(search.to);
  const { data, error, isFetching, refetch } = useQuery({
    queryKey: ["search", asked],
    queryFn: async ({ signal }) =>
      (await api.GET("/api/v1/trips/search", { params: { query: { from: search.from, to: search.to, date: search.date, passengers: search.people } }, signal })).data ?? [],
    retry: false,
  });
  const vans = data?.filter((offer) => offer.wholeVehiclePrice !== undefined && offer.seats >= search.people);
  return (
    <div className="flex flex-col gap-4">
      <h1 className="text-2xl font-bold">
        {from && to ? t("hireTitle", { from: name(from), to: name(to) }) : t("goVan")}
        <span className="block text-base font-normal text-muted">{dayOfWeek(search.date)}</span>
      </h1>
      {vans ? (
        <>
          <p role="status" className="text-muted">
            {vans.length > 0 ? t("hireCount", { count: vans.length }) : t("hireNone")}
          </p>
          <ul className="flex flex-col gap-3">
            {vans.map((offer) => (
              <li key={offer.id}>
                <VanCard offer={offer} asked={asked} />
              </li>
            ))}
          </ul>
        </>
      ) : (
        <Waiting part error={isFetching ? undefined : error} retry={refetch} own={{ SAME_PLACE: "goPlaces" }} />
      )}
      <AskCard asked={asked} />
    </div>
  );
}

function VanCard({ offer, asked }: { offer: Offer; asked: string }) {
  const { t } = useTranslation();
  const money = useMoney();
  const rated = useRated();
  return (
    <Link to={`/full-van/${offer.id}?${asked}&on=${offer.pickup.id}&off=${offer.dropoff.id}`} className="flex flex-wrap gap-x-6 gap-y-4 rounded-2xl border border-line bg-surface p-5 hover:border-blue">
      <div className="min-w-0 flex-[2_1_15rem]">
        <RouteLine on={offer.pickup} off={offer.dropoff} />
      </div>
      <div className="flex min-w-0 flex-[1_1_11rem] flex-col items-start gap-1">
        <span className="font-semibold">{offer.vehicle}</span>
        <span className="text-sm text-muted">{rated(offer.company, offer.rating)}</span>
        <span className="text-sm">{[t(offer.airConditioned ? "findAc" : "findNoAc"), t("tripSeatCount", { count: offer.seats })].join(" · ")}</span>
        <Pill tone="good">{t("findVerified")}</Pill>
      </div>
      <div className="flex flex-[1_1_8rem] flex-col sm:text-right">
        <span className="text-xl font-bold">{money(offer.wholeVehiclePrice ?? 0)}</span>
        <span className="text-sm text-muted">{t("hireThePrice")}</span>
      </div>
    </Link>
  );
}

function AskCard({ asked }: { asked: string }) {
  const { t } = useTranslation();
  return (
    <Card className="flex flex-col items-start gap-3">
      <h2 className="text-lg font-bold">{t("hireOther")}</h2>
      <p className="text-muted">{t("hireOtherHelp")}</p>
      <Button variant="outline" asChild>
        <Link to={`/hire?${asked}`}>{t("hireAsk")}</Link>
      </Button>
    </Card>
  );
}
