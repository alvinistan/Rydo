import { Facts, Panel, Pill } from "@marketplace/design-system";
import { hasCode, useCatalogue, useDates, useMoney, usePlaceName, Waiting } from "@marketplace/web-core";
import { useTranslation } from "react-i18next";
import { Link, useParams, useSearchParams } from "react-router";
import { RouteLine } from "../route-line";
import { readSearch, writeSearch } from "../search";
import { Closed } from "./cars-page";
import { isAgreed, usePriceOffer } from "./offers";
import { CarPhotos, OwnerFace } from "./photos";
import { useLuggage } from "./ride-page";
import { carName, type OfferDetail, wishes } from "./rides";
import { RatingText } from "./reviews";
import { SeatPicker } from "./seat-picker";
import { useCarOffer } from "./use-rides";

export function CarOfferPage() {
  const { id = "" } = useParams();
  const { data, error, isFetching, refetch } = useCarOffer(id);
  if (data) return <Details detail={data} />;
  if (hasCode(error, "CAR_SHARING_CLOSED")) return <Closed />;
  return <Waiting error={isFetching ? undefined : error} retry={refetch} own={{ TRIP_NOT_ON_SALE: "rideGone" }} />;
}

function Details({ detail }: { detail: OfferDetail }) {
  const { offer, stops } = detail;
  const { t, i18n } = useTranslation();
  const { today, calendarDay, dayOfWeek, day, time } = useDates();
  const { name } = usePlaceName();
  const money = useMoney();
  const luggage = useLuggage();
  const catalogue = useCatalogue();
  const [params] = useSearchParams();
  const search = readSearch(params, today);
  const on = stops.find((stop) => stop.id === params.get("on")) ?? offer.pickup;
  const off = stops.find((stop) => stop.id === params.get("off")) ?? offer.dropoff;
  const priceOffer = usePriceOffer("passenger", params.get("offer")).data;
  const agreed = priceOffer && priceOffer.tripId === offer.id && isAgreed(priceOffer) ? priceOffer : undefined;
  const features = (catalogue.data?.features ?? []).flatMap((feature) => {
    const value = detail.features.find((one) => one.id === feature.id)?.value;
    const label = (i18n.language === "ta" ? feature.nameTa : i18n.language === "si" ? feature.nameSi : undefined) ?? feature.name;
    return value ? [[label, value === "true" ? t("yes") : value] as [string, string]] : [];
  });
  const gears = offer.transmission === "AUTOMATIC" ? t("shareAutomatic") : offer.transmission === "MANUAL" ? t("shareManual") : undefined;
  return (
    <div className="flex flex-col gap-5">
      {search.from && (
        <Link to={`/cars?${writeSearch(search)}`} className="flex min-h-11 items-center self-start font-semibold text-blue-dark underline">
          {t("rideBackToAll", { day: dayOfWeek(calendarDay(on.at)) })}
        </Link>
      )}
      <h1 className="text-2xl font-bold">{carName(offer)}</h1>
      <CarPhotos trip={offer.id} car={carName(offer)} />
      <div className="flex flex-col gap-5 lg:flex-row lg:items-start">
        <div className="flex min-w-0 flex-1 flex-col gap-5">
          <Panel title={t("tripDetailsTitle")}>
            <RouteLine on={on} off={off} />
            <Facts
              rows={[
                [t("rideStops"), stops.slice(1, -1).map((stop) => `${name(stop.place)}, ${time(stop.at)}`).join("; ") || t("ownNone")],
                [t("tripSeats"), t("rideSeatsLeft", { free: offer.freeSeats, count: offer.seats })],
                [t("rideLuggage"), luggage(offer)],
                [t("rideOwnerWishes"), offer.wishes.map((wish) => t(wishes[wish])).join(", ") || t("ownNone")],
              ]}
            />
            {detail.detourKm > 0 && (
              <Link to={`/cars/${offer.id}/place?${params}`} className="inline-flex min-h-11 items-center self-start font-semibold text-blue-dark underline">
                {t("askPlaceLink")}
              </Link>
            )}
          </Panel>
          <Panel title={t("rideInCar")}>
            <Facts
              rows={[
                [t("findAc"), t(offer.airConditioned ? "yes" : "no")],
                [t("shareGears"), gears],
                [t("ownLuggage"), offer.largeBags?.toString()],
                ...features,
              ]}
            />
          </Panel>
        </div>
        <div className="flex min-w-0 flex-1 flex-col gap-5">
          <Panel title={t("findPrice")}>
            <p className="text-2xl font-bold">{money((agreed ?? offer).seatPrice)}</p>
            {agreed && (
              <span>
                <Pill tone="good">{t("offerAgreed")}</Pill>
              </span>
            )}
            {offer.negotiable && !agreed && (
              <span>
                <Pill tone="plain">{t("rideOffers")}</Pill>
              </span>
            )}
          </Panel>
          <SeatPicker detail={detail} on={on.id} off={off.id} agreed={agreed} />
          <Panel title={t("shareCarOwner")}>
            <p className="flex items-center gap-4 font-semibold">
              <OwnerFace name={offer.owner} trip={offer.id} />
              {offer.owner}
            </p>
            <p>
              <RatingText rating={offer.rating} />
            </p>
            <p className="text-muted">{t("rideSince", { date: day(detail.ownerSince) })}</p>
            <p>
              <span className="font-semibold">{t("rideCheckedByUs")}: </span>
              {t("rideCheckedList")}
            </p>
            <Link to={`/cars/${offer.id}/owner?${params}`} className="inline-flex min-h-11 items-center self-start font-semibold text-blue-dark underline">
              {t("profileSee")}
            </Link>
          </Panel>
          <p className="rounded-2xl bg-blue/10 p-4">{t("ridePrivate")}</p>
        </div>
      </div>
    </div>
  );
}
