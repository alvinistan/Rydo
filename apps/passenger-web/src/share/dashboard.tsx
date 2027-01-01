import { Button, Card } from "@marketplace/design-system";
import { Failure, paperNames, useDates, useMoney, Waiting } from "@marketplace/web-core";
import type { ReactNode } from "react";
import { useTranslation } from "react-i18next";
import { Link } from "react-router";
import { RideCard } from "../rides/my-rides-page";
import { usePriceOffers, waitsFor } from "../rides/offers";
import { OffersToAnswer } from "../rides/price-offers-page";
import { RatingText, useMyReviews } from "../rides/reviews";
import { nextRide } from "../rides/rides";
import { useCarPayouts, useCarSharingOpen, useRides } from "../rides/use-rides";
import { endingPapers, type Registration } from "./registration";

/** What an approved owner wants to know first. Each part loads on its own, so one failure leaves the rest. */
export function Dashboard({ registration }: { registration: Registration }) {
  const { t } = useTranslation();
  const { day, today } = useDates();
  const open = useCarSharingOpen();
  return (
    <>
      <div className="flex flex-wrap items-center justify-between gap-3">
        <h1 className="text-2xl font-bold break-words">{t("dashHello", { name: registration.driver?.fullName ?? "" })}</h1>
        <Button asChild>
          <Link to="/share-your-car/trips/new">{t("rideNew")}</Link>
        </Button>
      </div>
      {open.data === false && <p className="rounded-2xl bg-orange/10 p-4 text-orange-text">{t("rideClosedOwner")}</p>}
      <Offer />
      <NextTrip />
      <div className="grid gap-3 sm:grid-cols-2">
        <Payout />
        <Rating />
      </div>
      {endingPapers(registration, today).map(({ path, of, type, on, over }) => {
        const name = paperNames[type];
        const paper = [name ? t(name) : type, of].filter(Boolean).join(", ");
        return (
          <Link key={path + type} to={path} className={`rounded-2xl p-4 font-semibold underline ${over ? "bg-danger/10 text-danger" : "bg-orange/10 text-orange-text"}`}>
            {t(over ? "dashPaperOver" : "dashPaperEnds", { paper, day: day(on) })}
          </Link>
        );
      })}
    </>
  );
}

/** One offer is shown as it is. Several are counted. */
function Offer() {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const money = useMoney();
  const [offer, ...more] = (usePriceOffers("owner").data ?? []).filter((one) => waitsFor(one, "owner"));
  if (!offer) return null;
  if (more.length > 0) return <OffersToAnswer />;
  return (
    <Link to={`/share-your-car/offers/${offer.id}`} className="flex flex-col gap-1 rounded-2xl bg-orange/10 p-4 text-orange-text">
      <span className="font-bold underline">{t("dashOffer", { price: money(offer.seatPrice) })}</span>
      <span>{t("dashOfferWho", { name: offer.passenger || t("offerSomebody"), count: offer.seats, time: dayTime(offer.departsAt) })}</span>
      {offer.until && <span>{t("offerUntil", { time: dayTime(offer.until) })}</span>}
    </Link>
  );
}

function NextTrip() {
  const { t } = useTranslation();
  const { data, error, refetch } = useRides();
  const offers = usePriceOffers("owner").data ?? [];
  const ride = data && nextRide(data, new Date());
  const talks = offers.filter((one) => one.tripId === ride?.id && (one.status === "SENT" || one.status === "COUNTERED")).reduce((sum, one) => sum + one.seats, 0);
  return (
    <section className="flex flex-col gap-3">
      <h2 className="text-xl font-bold">{t("dashNext")}</h2>
      {!data && <Waiting part error={error} retry={refetch} />}
      {data && !ride && <p className="text-muted">{t("dashNone")}</p>}
      {ride && <RideCard ride={ride}>{talks > 0 && <span className="text-muted">{t("dashTalks", { count: talks })}</span>}</RideCard>}
      <Link to="/share-your-car/trips" className="inline-flex min-h-11 items-center self-start font-semibold text-blue-dark underline">
        {t("rideMine")}
      </Link>
    </section>
  );
}

function Payout() {
  const { t } = useTranslation();
  const { day } = useDates();
  const money = useMoney();
  const { data, error } = useCarPayouts();
  return (
    <Tile to="/share-your-car/earnings" title={t("dashPayout")} error={error}>
      {data && (
        <>
          <span className="text-2xl font-bold">{money(data.nextAmount)}</span>
          <span className="text-sm text-muted">{data.heldSince ? t("payOnHold") : day(data.nextPayoutOn)}</span>
        </>
      )}
    </Tile>
  );
}

function Rating() {
  const { t } = useTranslation();
  const { data, error } = useMyReviews();
  return (
    <Tile to="/share-your-car/reviews" title={t("rateYours")} error={error}>
      {data && (
        <span className="text-xl font-bold">
          <RatingText rating={data.rating} />
        </span>
      )}
    </Tile>
  );
}

function Tile({ to, title, error, children }: { to: string; title: string; error: unknown; children: ReactNode }) {
  return (
    <Link to={to}>
      <Card className="flex h-full flex-col gap-1 p-4 hover:border-blue">
        <span className="text-sm text-muted">{title}</span>
        {children}
        <Failure error={error} />
      </Card>
    </Link>
  );
}
