import type { components } from "@marketplace/api-client";
import { Button, Card, cn, Panel, Pill } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { api, Failure, useDates, Waiting } from "@marketplace/web-core";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { useState } from "react";
import { useTranslation } from "react-i18next";
import { Link, useParams } from "react-router";
import { type Booking, useBooking } from "./api";
import { RouteLine } from "./route-line";

type Praise = components["schemas"]["ReviewPraise"];
type Rating = components["schemas"]["CompanyRating"];
type Own = components["schemas"]["OwnReview"];

const words = ["vanRateStar1", "vanRateStar2", "vanRateStar3", "vanRateStar4", "vanRateStar5"] as const;

const praises = {
  ON_TIME: "vanRateOnTime",
  CLEAN_VAN: "vanRateCleanVan",
  SAFE_DRIVING: "vanRateSafeDriving",
  HELPFUL_DRIVER: "vanRateHelpfulDriver",
} as const satisfies Record<Praise, MessageKey>;

const errors = { TRIP_NOT_FINISHED: "vanRateNotYet", TOO_LATE_TO_REVIEW: "vanRateOver" } as const;

function useAverage() {
  const { i18n } = useTranslation();
  const number = new Intl.NumberFormat(i18n.language, { minimumFractionDigits: 1, maximumFractionDigits: 1 });
  return (rating: Rating) => number.format(rating.average);
}

/** A company with its rating, for a list. */
export function useRated() {
  const { t } = useTranslation();
  const average = useAverage();
  return (company: string, rating?: Rating) => (rating ? `${company}, ${average(rating)} (${rating.reviews})` : t("vanRateNew", { company }));
}

function useRatingText() {
  const { t } = useTranslation();
  const average = useAverage();
  return (rating: Rating) => t(rating.reviews === 1 ? "vanRateTrip" : "vanRateTrips", { average: average(rating), count: rating.reviews });
}

/** A company with a way to what passengers say about it. */
export function RatedCompany({ trip, company, rating }: { trip: string; company: string; rating?: Rating }) {
  const { t } = useTranslation();
  const text = useRatingText();
  if (!rating) return <p className="text-muted">{t("vanRateNew", { company })}</p>;
  return (
    <p className="flex flex-wrap items-center gap-x-3 text-muted">
      {company}
      <Link to={`/trips/${trip}/reviews`} className="inline-flex min-h-11 items-center font-semibold text-blue-dark underline">
        {text(rating)}
      </Link>
    </p>
  );
}

function Stars({ count }: { count: number }) {
  const { t } = useTranslation();
  return (
    <span role="img" aria-label={t("vanRateOf5", { stars: count })} className="text-xl leading-none">
      <span className="text-orange-text">{"★".repeat(count)}</span>
      <span className="text-line">{"★".repeat(5 - count)}</span>
    </span>
  );
}

const Praised = ({ praise }: { praise: Praise[] }) => {
  const { t } = useTranslation();
  if (praise.length === 0) return null;
  return (
    <p className="flex flex-wrap gap-2">
      {praise.map((one) => (
        <Pill key={one} tone="plain">
          {t(praises[one])}
        </Pill>
      ))}
    </p>
  );
};

/** What passengers say about the company of a trip that is on sale. */
export function ReviewsPage() {
  const { id = "" } = useParams();
  const { t } = useTranslation();
  const { dayOf } = useDates();
  const text = useRatingText();
  const { data, error, refetch } = useQuery({
    queryKey: ["reviews", id],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/trips/{id}/reviews", { params: { path: { id } }, signal })).data,
    retry: false,
  });
  if (!data) return <Waiting error={error} retry={refetch} own={{ TRIP_NOT_FOUND: "errorTripGone", TRIP_NOT_ON_SALE: "errorTripGone" }} />;
  return (
    <div className="mx-auto flex w-full max-w-2xl flex-col gap-5">
      <h1 className="text-2xl font-bold wrap-anywhere">{data.company}</h1>
      <p>{data.rating ? text(data.rating) : t("vanRateNone")}</p>
      {data.reviews.length > 0 && (
        <section className="flex flex-col gap-3">
          <h2 className="text-xl font-bold">{t("vanRateSay")}</h2>
          <ul className="flex flex-col gap-3">
            {data.reviews.map((review) => (
              <li key={`${review.at} ${review.author}`}>
                <Card className="flex flex-col gap-3 p-5">
                  <div className="flex flex-wrap items-center justify-between gap-2">
                    <span className="font-semibold">{review.author || t("vanRateSomebody")}</span>
                    <Stars count={review.rating} />
                  </div>
                  <Praised praise={review.praise} />
                  {review.comment && <p className="wrap-anywhere">{review.comment}</p>}
                  <p className="text-sm text-muted">{dayOf(review.at)}</p>
                </Card>
              </li>
            ))}
          </ul>
        </section>
      )}
    </div>
  );
}

/** The bookings that can be rated now. */
export const useToRate = () =>
  useQuery({ queryKey: ["to-review"], queryFn: async ({ signal }) => (await api.GET("/api/v1/bookings/to-review", { signal })).data ?? [] });

/** Rates a finished trip, or shows how it was rated. */
export function RatePage() {
  const { id = "" } = useParams();
  const booking = useBooking(id);
  const open = useToRate();
  if (!booking.data) return <Waiting error={booking.isFetching ? undefined : booking.error} retry={booking.refetch} />;
  if (!open.data) return <Waiting error={open.isFetching ? undefined : open.error} retry={open.refetch} />;
  return open.data.includes(id) ? <Rate booking={booking.data} /> : <Rated booking={booking.data} />;
}

function Rate({ booking }: { booking: Booking }) {
  const { t } = useTranslation();
  const queries = useQueryClient();
  const [stars, setStars] = useState(0);
  const [praise, setPraise] = useState<Praise[]>([]);
  const [comment, setComment] = useState("");
  const path = { params: { path: { id: booking.id } } };
  const send = useMutation({
    mutationFn: () => api.POST("/api/v1/bookings/{id}/review", { ...path, body: { rating: stars, praise, ...(comment.trim() && { comment: comment.trim() }) } }),
    onSettled: async (answer) => {
      if (answer?.data) queries.setQueryData(["own-review", booking.id], answer.data);
      await queries.invalidateQueries({ queryKey: ["to-review"] });
    },
  });
  const word = words[stars - 1];
  return (
    <form
      className="mx-auto flex w-full max-w-2xl flex-col gap-6"
      onSubmit={(event) => {
        event.preventDefault();
        send.mutate();
      }}
    >
      <h1 className="text-2xl font-bold">{t("vanRateTitle")}</h1>
      <Journey booking={booking} />
      <fieldset className="flex flex-col items-center gap-2">
        <legend className="sr-only">{t("vanRateStars")}</legend>
        <div className="flex gap-1 sm:gap-3">
          {words.map((name, index) => (
            <label key={name} className="relative grid size-12 cursor-pointer place-items-center rounded-xl has-focus-visible:outline-2 has-focus-visible:outline-blue">
              <input type="radio" name="stars" required aria-label={t(name)} checked={stars === index + 1} onChange={() => setStars(index + 1)} className="absolute inset-0 size-full cursor-pointer opacity-0" />
              <span aria-hidden className={cn("text-5xl leading-none", index < stars ? "text-orange" : "text-line")}>
                ★
              </span>
            </label>
          ))}
        </div>
        <p className="min-h-7 text-lg font-semibold">{word && t(word)}</p>
      </fieldset>
      <fieldset className="flex flex-col gap-3">
        <legend className="mb-3 font-semibold">{t("vanRateGood")}</legend>
        <div className="flex flex-wrap gap-2">
          {(Object.keys(praises) as Praise[]).map((one) => (
            <label
              key={one}
              className="flex min-h-11 cursor-pointer items-center gap-2 rounded-xl border border-line bg-surface px-4 font-semibold has-checked:border-blue has-checked:text-blue-dark has-focus-visible:outline-2 has-focus-visible:outline-blue"
            >
              <input type="checkbox" className="size-4" checked={praise.includes(one)} onChange={(event) => setPraise(event.target.checked ? [...praise, one] : praise.filter((other) => other !== one))} />
              {t(praises[one])}
            </label>
          ))}
        </div>
      </fieldset>
      <label className="flex flex-col gap-2 font-semibold">
        {t("vanRateMore")}
        <textarea
          rows={4}
          maxLength={1000}
          value={comment}
          onChange={(event) => setComment(event.target.value)}
          className="w-full rounded-xl border border-line bg-surface p-3 font-normal"
        />
      </label>
      <p className="text-sm text-muted">{t("vanRatePublic")}</p>
      <Failure error={send.error} own={errors} />
      <Button type="submit" disabled={stars === 0 || send.isPending}>
        {t("vanRateSend")}
      </Button>
    </form>
  );
}

function Rated({ booking }: { booking: Booking }) {
  const { t } = useTranslation();
  const { data, isPending } = useQuery({
    queryKey: ["own-review", booking.id],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/bookings/{id}/review", { params: { path: { id: booking.id } }, signal })).data as Own,
    retry: false,
  });
  if (isPending) return <Waiting retry={() => undefined} />;
  return (
    <div className="mx-auto flex w-full max-w-2xl flex-col items-start gap-5">
      <h1 className="text-2xl font-bold">{t(data ? "vanRateThanks" : booking.status === "COMPLETED" ? "vanRateOver" : "vanRateNotYet")}</h1>
      <Journey booking={booking} />
      {data && (
        <Panel title={t("vanRateTitle")} className="w-full">
          <Stars count={data.rating} />
          <Praised praise={data.praise} />
          {data.comment && <p className="wrap-anywhere">{data.comment}</p>}
        </Panel>
      )}
      <Button asChild variant="outline">
        <Link to="/my-trips">{t("mineTitle")}</Link>
      </Button>
    </div>
  );
}

const Journey = ({ booking }: { booking: Booking }) => (
  <Card className="flex w-full flex-col gap-3 p-5">
    <span className="font-semibold">{booking.company}</span>
    <RouteLine on={booking.pickup} off={booking.dropoff} />
  </Card>
);
