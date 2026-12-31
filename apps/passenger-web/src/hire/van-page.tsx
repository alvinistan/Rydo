import { Button, Facts, Panel, Pill } from "@marketplace/design-system";
import { useDates, useMoney, Waiting } from "@marketplace/web-core";
import { useTranslation } from "react-i18next";
import { Link, useParams, useSearchParams } from "react-router";
import { bookingErrors, chosenStops, useOffer } from "../api";
import { RatedCompany } from "../ratings";
import { RouteLine } from "../route-line";
import { readSearch, writeSearch } from "../search";

/** One whole van at its fixed price. */
export function VanPage() {
  const { t } = useTranslation();
  const { today, calendarDay, dayOfWeek } = useDates();
  const money = useMoney();
  const { id = "" } = useParams();
  const [params] = useSearchParams();
  const { data, error, isFetching, refetch } = useOffer(id);
  if (!data) return <Waiting error={isFetching ? undefined : error} retry={refetch} own={bookingErrors} />;
  const { offer, description } = data;
  const search = readSearch(params, today);
  const { on, off } = chosenStops(data, params);
  const price = offer.wholeVehiclePrice;
  return (
    <div className="mx-auto flex w-full max-w-2xl flex-col gap-5">
      {search.from && (
        <Link to={`/full-van?${writeSearch(search)}`} className="flex min-h-11 items-center self-start font-semibold text-blue-dark underline">
          {t("findBack", { day: dayOfWeek(calendarDay(on.at)) })}
        </Link>
      )}
      <Panel title={offer.vehicle} action={<Pill tone="good">{t("findVerified")}</Pill>}>
        <RatedCompany trip={offer.id} company={offer.company} rating={offer.rating} />
        <RouteLine on={on} off={off} />
        <p>
          {[
            t(offer.airConditioned ? "findAc" : "findNoAc"),
            t("tripSeatCount", { count: offer.seats }),
            ...(offer.luggagePieces === undefined ? [] : [t("findBags", { count: offer.luggagePieces })]),
          ].join(" · ")}
        </p>
        {description && <p className="wrap-anywhere">{description}</p>}
      </Panel>
      <section className="flex flex-col gap-1 rounded-2xl bg-blue/10 p-4">
        <h2 className="font-bold">{t("hireOnlyYou")}</h2>
        {offer.seatPrice !== undefined && <p>{t("hireFirstNote")}</p>}
      </section>
      <Panel title={t("tripCancelling")}>
        <p className="text-muted">{t("tripCancelTerms", { hours: offer.freeCancellationHours, percent: offer.lateRefundPercent })}</p>
      </Panel>
      {price === undefined ? (
        <p role="alert" className="font-medium text-danger">
          {t("errorVanGone")}
        </p>
      ) : (
        <Panel title={t("hireVan")}>
          <Facts rows={[[t("payTotal"), money(price)]]} />
          <Button asChild>
            <Link to={`/full-van/${id}/book?${writeSearch(search)}&on=${on.id}&off=${off.id}`}>{t("hireButton")}</Link>
          </Button>
        </Panel>
      )}
    </div>
  );
}
