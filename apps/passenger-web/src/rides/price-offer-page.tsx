import { Button, cn, Facts, Panel, Pill } from "@marketplace/design-system";
import { api, Failure, useDates, useMoney, usePlaceName, Waiting } from "@marketplace/web-core";
import { useState } from "react";
import { useTranslation } from "react-i18next";
import { Link, useParams } from "react-router";
import { isAgreed, offerErrors, offerState, type PriceOffer, type Side, useMove, usePriceOffer, waitsFor } from "./offers";
import { RatingText } from "./reviews";
import { MessageField, PriceChoice, usePriceChoice } from "./price-choice";
import { offerPath } from "./price-offers-page";
import { earnings } from "./rides";
import { Sure } from "./sure";

/** One price offer with every step so far, and what this side can do now. */
export function PriceOfferPage({ side }: { side: Side }) {
  const { id = "" } = useParams();
  const { data, error, isFetching, refetch } = usePriceOffer(side, id);
  // A new step starts the form for the answer again.
  return data ? <Details key={data.steps.length} offer={data} side={side} /> : <Waiting error={isFetching ? undefined : error} retry={refetch} own={offerErrors} />;
}

function Details({ offer, side }: { offer: PriceOffer; side: Side }) {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const { name } = usePlaceName();
  const money = useMoney();
  const owner = side === "owner";
  const [text, tone] = offerState(offer, side);
  const params = { path: { id: offer.id } };
  const accept = useMove(side, () => {
    const body = { seatPrice: offer.seatPrice };
    return owner ? api.POST("/api/v1/car-sharing/owner/offers/{id}/accept", { params, body }) : api.POST("/api/v1/car-sharing/offers/{id}/accept", { params, body });
  });
  const refuse = useMove(side, () => (owner ? api.POST("/api/v1/car-sharing/owner/offers/{id}/refuse", { params }) : api.POST("/api/v1/car-sharing/offers/{id}/refuse", { params })));
  const withdraw = useMove(side, () => api.POST("/api/v1/car-sharing/offers/{id}/withdraw", { params }));
  const busy = accept.isPending || refuse.isPending || withdraw.isPending;
  const answering = (offer.status === "SENT" || offer.status === "COUNTERED") && waitsFor(offer, side);
  return (
    <div className="mx-auto flex w-full max-w-2xl flex-col gap-5">
      <Link to={offerPath(side)} className="inline-flex min-h-11 items-center self-start font-semibold text-blue-dark underline">
        {t(owner ? "offerReceived" : "offerMine")}
      </Link>
      <div className="flex flex-wrap items-center justify-between gap-3">
        <h1 className="text-2xl font-bold">
          {owner ? offer.passenger || t("offerSomebody") : t("offerTitle")}
          <span className="block text-base font-normal text-muted">
            {t("findTitle", { from: name(offer.from), to: name(offer.to) })}, {dayTime(offer.departsAt)}
          </span>
          <span className="block text-base font-normal text-muted">
            {offer.car} · {t("offerSeats", { count: offer.seats })}
          </span>
          {owner && (
            <span className="block text-base font-normal">
              <RatingText rating={offer.passengerRating} />
            </span>
          )}
        </h1>
        <Pill tone={tone}>{t(text)}</Pill>
      </div>
      {offer.until && !offer.bookingId && <p className="font-semibold">{t(offer.status === "ACCEPTED" ? "offerBookUntil" : "offerUntil", { time: dayTime(offer.until) })}</p>}
      <Steps offer={offer} side={side} />
      <Panel title={t("offerEach", { price: money(offer.seatPrice) })}>
        <Money offer={offer} price={offer.seatPrice} />
        <Failure error={accept.error ?? refuse.error ?? withdraw.error} own={offerErrors} />
        {answering && (
          <div className="flex flex-wrap items-start gap-3">
            <Button disabled={busy} onClick={() => accept.mutate()}>
              {t("offerAccept", { price: money(offer.seatPrice) })}
            </Button>
            <Sure action={t("offerRefuse")} question={t("offerRefuseSure")} disabled={busy} onSure={() => refuse.mutate()} />
          </div>
        )}
        {isAgreed(offer) && owner && <p>{t("offerOwnerAgreed")}</p>}
        {isAgreed(offer) && !owner && (
          <>
            <p>{t("offerOpen")}</p>
            <Button asChild className="self-start">
              <Link to={`/cars/${offer.tripId}?offer=${offer.id}`}>{t("offerChoose")}</Link>
            </Button>
          </>
        )}
        {offer.bookingId && !owner && (
          <Button asChild variant="outline" className="self-start">
            <Link to={`/car-bookings/${offer.bookingId}`}>{t("rideBooked")}</Link>
          </Button>
        )}
      </Panel>
      {answering && (offer.lowestPrice === undefined ? <p className="rounded-2xl bg-blue/10 p-4">{t("offerLastWord")}</p> : <Counter offer={offer} side={side} low={offer.lowestPrice} disabled={busy} />)}
      {!owner && (offer.status === "SENT" || isAgreed(offer)) && (
        <Sure action={t("offerTakeBack")} question={t("offerTakeBackSure")} disabled={busy} onSure={() => withdraw.mutate()} />
      )}
      <p className="text-sm text-muted">{t("offerKept")}</p>
    </div>
  );
}

/** The passenger sees the whole price. The owner also sees what is left after the commission. */
function Money({ offer, price }: { offer: PriceOffer; price: number }) {
  const { t } = useTranslation();
  const money = useMoney();
  const percent = offer.commissionPercent;
  const { sum, commission, rest } = earnings(price, offer.seats, percent ?? 0);
  return (
    <Facts
      rows={[
        [t("payTotal"), money(sum)],
        ...(percent === undefined
          ? []
          : ([
              [t("tripCommission", { percent: String(percent) }), money(commission)],
              [t("tripYouGet"), money(rest)],
            ] as [string, string][])),
      ]}
    />
  );
}

const outcomes = { ACCEPT: "offerAccepted", REFUSE: "offerRefused", WITHDRAW: "offerWithdrawn", EXPIRE: "offerExpired" } as const;

function Steps({ offer, side }: { offer: PriceOffer; side: Side }) {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const money = useMoney();
  const owner = side === "owner";
  const other = owner ? offer.passenger || t("offerSomebody") : offer.owner;
  return (
    <ol className="flex flex-col gap-3">
      {offer.steps.map((step) => {
        if (step.action === "EXPIRE") {
          return (
            <li key={step.at} className="self-center text-sm text-muted">
              {t("offerExpired")}, {dayTime(step.at)}
            </li>
          );
        }
        const mine = step.byPassenger !== owner;
        return (
          <li key={step.at} className={cn("flex max-w-[85%] flex-col gap-1 rounded-2xl p-3.5", mine ? "self-end bg-blue/10" : "self-start border border-line bg-surface")}>
            <span className="text-sm text-muted">
              {mine ? t("offerYou") : other}, {dayTime(step.at)}
            </span>
            <span className="text-lg font-bold">{step.action === "OFFER" || step.action === "COUNTER" ? t("offerEach", { price: money(step.seatPrice ?? 0) }) : t(outcomes[step.action])}</span>
            {step.message && <span className="break-words">{step.message}</span>}
          </li>
        );
      })}
    </ol>
  );
}

function Counter({ offer, side, low, disabled }: { offer: PriceOffer; side: Side; low: number; disabled: boolean }) {
  const { t } = useTranslation();
  const range = { low, high: offer.askedPrice };
  const choice = usePriceChoice(offer.seatPrice, range);
  const [message, setMessage] = useState("");
  const send = useMove(side, (seatPrice: number) => {
    const input = { params: { path: { id: offer.id } }, body: { seatPrice, ...(message.trim() && { message }) } };
    return side === "owner" ? api.POST("/api/v1/car-sharing/owner/offers/{id}/counter", input) : api.POST("/api/v1/car-sharing/offers/{id}/counter", input);
  });
  const { price } = choice;
  return (
    <Panel title={t("offerCounter")}>
      <PriceChoice choice={choice} range={range} />
      {price !== undefined && <Money offer={offer} price={price} />}
      <MessageField value={message} onChange={setMessage} />
      <Failure error={send.error} own={offerErrors} />
      <Button variant="outline" className="self-start" disabled={disabled || send.isPending || price === undefined || price === offer.seatPrice} onClick={() => price !== undefined && send.mutate(price)}>
        {t("offerCounterSend")}
      </Button>
    </Panel>
  );
}
