import { Button, Card, Pill } from "@marketplace/design-system";
import { api, Failure, useDates, useMoney, usePlaceName, Waiting } from "@marketplace/web-core";
import { useMutation, useQueryClient } from "@tanstack/react-query";
import { useTranslation } from "react-i18next";
import { Link, useParams } from "react-router";
import { bookingErrors, type HireRequest, type Quote, useHireRequest } from "../api";
import { useRated } from "../ratings";
import { RouteLine } from "../route-line";

/** The prices of the owners for one request, the cheapest first. */
export function QuotesPage() {
  const { id = "" } = useParams();
  const { data, error, isFetching, refetch } = useHireRequest(id);
  if (!data) return <Waiting error={isFetching ? undefined : error} retry={refetch} />;
  return <Quotes request={data} />;
}

function Quotes({ request }: { request: HireRequest }) {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const { name } = usePlaceName();
  const queries = useQueryClient();
  const stop = useMutation({
    mutationFn: () => api.POST("/api/v1/private-hires/requests/{id}/cancel", { params: { path: { id: request.id } } }),
    onSettled: () => queries.invalidateQueries({ queryKey: ["hire-requests"] }),
  });
  const open = request.status === "OPEN" && new Date(request.pricesUntil) > new Date();
  const paying = request.quotes.some((quote) => quote.status === "ACCEPTED");
  const quotes = request.quotes.filter((quote) => (open ? quote.status === "OFFERED" : false) || quote.status === "ACCEPTED");
  return (
    <div className="mx-auto flex w-full max-w-2xl flex-col gap-5">
      <h1 className="text-2xl font-bold">
        {quotes.length > 0 && open ? t("hirePrices", { count: quotes.length }) : t("hireAskTitle")}
        <span className="block text-base font-normal text-muted">{t("findTitle", { from: name(request.from), to: name(request.to) })}</span>
      </h1>
      <Card className="flex flex-col gap-3">
        <RouteLine on={{ place: request.from, at: request.departsAt }} off={{ place: request.to, at: request.arrivesAt }} />
        <p>{[t("hirePeople", { count: request.passengers }), t("findBags", { count: request.largeBags }), ...(request.airConditioned ? [t("findAc")] : [])].join(" · ")}</p>
        {request.note && <p className="wrap-anywhere text-muted">{request.note}</p>}
      </Card>
      {open && quotes.length === 0 && <p role="status">{t("hireWaiting", { time: dayTime(request.answersUntil) })}</p>}
      {!open && request.status !== "ACCEPTED" && <p role="status">{t("errorHireEnded")}</p>}
      <ul className="flex flex-col gap-3">
        {quotes.map((quote) => (
          <li key={quote.id}>
            <QuoteCard request={request} quote={quote} locked={paying} />
          </li>
        ))}
      </ul>
      {open && quotes.length > 0 && !paying && <p className="text-center text-sm text-muted">{t("hireValid", { time: dayTime(request.pricesUntil) })}</p>}
      <Failure error={stop.error} own={bookingErrors} />
      {open && !paying && (
        <Button variant="outline" disabled={stop.isPending} onClick={() => stop.mutate()}>
          {t("hireStop")}
        </Button>
      )}
    </div>
  );
}

function QuoteCard({ request, quote, locked }: { request: HireRequest; quote: Quote; locked: boolean }) {
  const { t } = useTranslation();
  const money = useMoney();
  const rated = useRated();
  const items = [
    [t("hireFuel"), quote.fuelIncluded],
    [t("hireTolls"), quote.tollsIncluded],
    [t("hireParking"), quote.parkingIncluded],
  ] as const;
  const included = [...items.filter(([, yes]) => yes).map(([text]) => text), ...(quote.waitingHoursIncluded > 0 ? [t("hireWaitingHours", { count: quote.waitingHoursIncluded })] : [])];
  const extra = [...items.filter(([, yes]) => !yes).map(([text]) => text), ...(quote.extraHourPrice === undefined ? [] : [t("hireExtraHour", { amount: money(quote.extraHourPrice) })])];
  return (
    <Card className="flex flex-col gap-3 p-5">
      <div className="flex flex-wrap items-start justify-between gap-2">
        <div className="flex flex-col">
          <span className="font-semibold">{rated(quote.company, quote.rating)}</span>
          <span className="text-sm text-muted">{[quote.vehicle, t("tripSeatCount", { count: quote.seats }), t(quote.airConditioned ? "findAc" : "findNoAc")].join(" · ")}</span>
        </div>
        <span className="text-xl font-bold">{money(quote.price)}</span>
      </div>
      <dl className="flex flex-col gap-1 text-sm">
        {included.length > 0 && (
          <div>
            <dt className="inline font-semibold text-green-text">{t("hireIncluded")}: </dt>
            <dd className="inline">{included.join(", ")}</dd>
          </div>
        )}
        {extra.length > 0 && (
          <div>
            <dt className="inline font-semibold">{t("hireExtra")}: </dt>
            <dd className="inline text-muted">{extra.join(", ")}</dd>
          </div>
        )}
      </dl>
      {quote.status === "ACCEPTED" ? (
        <>
          <Pill tone={request.status === "ACCEPTED" ? "good" : "wait"}>{t(request.status === "ACCEPTED" ? "hireBooked" : "hireBeingPaid")}</Pill>
          {quote.bookingId && (
            <Button asChild>
              <Link to={`/bookings/${quote.bookingId}`}>{t(request.status === "ACCEPTED" ? "ticketShow" : "minePay")}</Link>
            </Button>
          )}
        </>
      ) : (
        !locked && (
          <Button asChild>
            <Link to={`/hire/${request.id}/accept/${quote.id}`}>{t("hireAccept")}</Link>
          </Button>
        )
      )}
    </Card>
  );
}
