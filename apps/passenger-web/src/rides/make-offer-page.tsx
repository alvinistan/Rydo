import { Button, Facts, Panel } from "@marketplace/design-system";
import { api, Failure, hasCode, useMoney, Waiting } from "@marketplace/web-core";
import { type SyntheticEvent, useState } from "react";
import { useTranslation } from "react-i18next";
import { Link, Navigate, useNavigate, useParams, useSearchParams } from "react-router";
import { Closed } from "./cars-page";
import { offerErrors, openFor, useMove, usePriceOffers } from "./offers";
import { MessageField, PriceChoice, usePriceChoice } from "./price-choice";
import { carName, type OfferDetail } from "./rides";
import { useCarOffer } from "./use-rides";

/** A passenger names a lower price for a number of seats. */
export function MakeOfferPage() {
  const { id = "" } = useParams();
  const [params] = useSearchParams();
  const { data, error, isFetching, refetch } = useCarOffer(id);
  const mine = usePriceOffers("passenger");
  if (hasCode(error, "CAR_SHARING_CLOSED")) return <Closed />;
  if (!data || !mine.data) {
    return <Waiting error={isFetching || mine.isFetching ? undefined : (error ?? mine.error)} retry={() => Promise.all([refetch(), mine.refetch()])} own={offerErrors} />;
  }
  const open = openFor(mine.data, id);
  if (open) return <Navigate to={`/car-offers/${open.id}`} replace />;
  const seats = (params.get("seats") ?? "").split(",").filter(Boolean).length;
  if (seats === 0 || data.lowestOffer === undefined) return <Navigate to={`/cars/${id}?${params}`} replace />;
  return <Form detail={data} seats={seats} low={data.lowestOffer} />;
}

function Form({ detail, seats, low }: { detail: OfferDetail; seats: number; low: number }) {
  const { t } = useTranslation();
  const money = useMoney();
  const go = useNavigate();
  const [params] = useSearchParams();
  const high = detail.offer.seatPrice;
  // In the middle, on a round number, so that both directions are open.
  const [start] = useState(() => Math.min(high, Math.max(low, Math.round((low + high) / 100) * 50)));
  const range = { low, high };
  const choice = usePriceChoice(start, range);
  const [message, setMessage] = useState("");
  const send = useMove("passenger", (seatPrice: number) =>
    api.POST("/api/v1/car-sharing/trips/{id}/offers", { params: { path: { id: detail.offer.id } }, body: { seats, seatPrice, ...(message.trim() && { message }) } }),
  );
  const submit = (event: SyntheticEvent) => {
    event.preventDefault();
    if (choice.price !== undefined) send.mutate(choice.price, { onSuccess: (offer) => offer && void go(`/car-offers/${offer.id}`, { replace: true }) });
  };
  return (
    <form noValidate onSubmit={submit} className="mx-auto flex w-full max-w-2xl flex-col gap-5">
      <h1 className="text-2xl font-bold">
        {t("offerMake")}
        <span className="block text-base font-normal text-muted">{carName(detail.offer)}</span>
      </h1>
      <Panel title={t("offerSeats", { count: seats })}>
        <Facts rows={[[t("offerAsks"), money(high)]]} />
        <PriceChoice choice={choice} range={range} />
        <Facts rows={[[t("payTotal"), choice.price === undefined ? undefined : money(choice.price * seats)]]} />
        <MessageField value={message} onChange={setMessage} />
        <p className="text-sm text-muted">{t("offerSeen")}</p>
      </Panel>
      <p className="rounded-2xl bg-blue/10 p-4">
        {t("offerHow")} {t("offerOpen")}
      </p>
      <Failure error={send.error} own={offerErrors} />
      <div className="flex flex-wrap gap-3">
        <Button type="submit" disabled={send.isPending || choice.price === undefined} className="flex-1">
          {t("offerSend")}
        </Button>
        <Button asChild variant="outline">
          <Link to={`/cars/${detail.offer.id}?${params}`}>{t("payChooseAgain")}</Link>
        </Button>
      </div>
    </form>
  );
}
