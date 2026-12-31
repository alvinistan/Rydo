import { Card, Pill } from "@marketplace/design-system";
import { useDates, useMoney, usePlaceName, Waiting } from "@marketplace/web-core";
import { useTranslation } from "react-i18next";
import { Link } from "react-router";
import { RatingText } from "./reviews";
import { offerState, type Side, usePriceOffers, waitsFor } from "./offers";

export const offerPath = (side: Side) => (side === "owner" ? "/share-your-car/offers" : "/car-offers");

/** All offers of this person, or for the trips of this owner. The open ones come first. */
export function PriceOffersPage({ side }: { side: Side }) {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const { name } = usePlaceName();
  const money = useMoney();
  const { data, error, isFetching, refetch } = usePriceOffers(side);
  if (!data) return <Waiting error={isFetching ? undefined : error} retry={refetch} />;
  const owner = side === "owner";
  return (
    <div className="mx-auto flex w-full max-w-2xl flex-col gap-5">
      <h1 className="text-2xl font-bold">{t(owner ? "offerReceived" : "offerMine")}</h1>
      {data.length === 0 && <p className="text-muted">{t(owner ? "offerReceivedNone" : "offerNone")}</p>}
      <ul className="flex flex-col gap-3">
        {data.map((offer) => {
          const [text, tone] = offerState(offer, side);
          return (
            <li key={offer.id}>
              <Link to={`${offerPath(side)}/${offer.id}`}>
                <Card className="flex flex-col gap-1.5 p-4 hover:border-blue">
                  <span className="flex flex-wrap items-center justify-between gap-2">
                    <span className="font-bold">{owner ? offer.passenger || t("offerSomebody") : offer.owner}</span>
                    <Pill tone={tone}>{t(text)}</Pill>
                  </span>
                  <span>{t("findTitle", { from: name(offer.from), to: name(offer.to) })}</span>
                  <span className="text-muted">
                    {dayTime(offer.departsAt)} · {t("offerSeats", { count: offer.seats })}
                  </span>
                  {offer.passengerRating && <RatingText rating={offer.passengerRating} />}
                  <span className="font-bold">{t("offerEach", { price: money(offer.seatPrice) })}</span>
                  {offer.until && waitsFor(offer, side) && (
                    <span className="text-orange-text">{t(offer.status === "ACCEPTED" ? "offerBookUntil" : "offerUntil", { time: dayTime(offer.until) })}</span>
                  )}
                </Card>
              </Link>
            </li>
          );
        })}
      </ul>
      <Link to={owner ? "/share-your-car/trips" : "/my-car-rides"} className="inline-flex min-h-11 items-center self-start font-semibold text-blue-dark underline">
        {t(owner ? "rideMine" : "rideBooked")}
      </Link>
    </div>
  );
}

/** Shown where an owner already is, only while somebody waits. */
export function OffersToAnswer() {
  const { t } = useTranslation();
  const count = usePriceOffers("owner").data?.filter((offer) => waitsFor(offer, "owner")).length ?? 0;
  return count > 0 ? (
    <Link to={offerPath("owner")} className="rounded-2xl bg-orange/10 p-4 font-semibold text-orange-text underline">
      {t("offerToAnswer", { count })}
    </Link>
  ) : null;
}
