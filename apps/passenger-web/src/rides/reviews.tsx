import type { components } from "@marketplace/api-client";
import { Button, Card, cn, Facts, Panel } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { api, Failure, Field, hasCode, useDates, usePlaceName, Waiting } from "@marketplace/web-core";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { useState } from "react";
import { useTranslation } from "react-i18next";
import { Link, useParams, useSearchParams } from "react-router";
import { Closed } from "./cars-page";
import { OwnerFace } from "./photos";
import { answerTime } from "./rides";

type Rating = components["schemas"]["CarRating"];
type Review = components["schemas"]["CarReview"];
type OfBooking = components["schemas"]["CarBookingReviews"];

const link = "inline-flex min-h-11 items-center self-start font-semibold text-blue-dark underline";
const words = ["rate1", "rate2", "rate3", "rate4", "rate5"] as const satisfies readonly MessageKey[];
const errors = { REVIEW_CLOSED: "rateOver", REVIEW_WRITTEN: "rateWritten", BOOKING_NOT_FOUND: "notFoundTitle" } as const satisfies Record<string, MessageKey>;

/** Two reviews of 5 and 4 are 4.5, and one of 5 is 5.0. */
export function RatingText({ rating }: { rating: Rating | undefined }) {
  const { t } = useTranslation();
  return rating ? (
    <span>
      <span aria-hidden className="text-orange">
        ★{" "}
      </span>
      {t("rateFrom", { average: rating.average.toFixed(1), count: rating.count })}
    </span>
  ) : (
    <span className="text-muted">{t("rateNone")}</span>
  );
}

function Stars({ count }: { count: number }) {
  const { t } = useTranslation();
  return (
    <span role="img" aria-label={t("rateStars", { stars: count })} className="text-lg leading-none whitespace-nowrap text-orange">
      {"★".repeat(count)}
      <span className="text-muted">{"☆".repeat(5 - count)}</span>
    </span>
  );
}

function ReviewRow({ review }: { review: Review }) {
  const { t } = useTranslation();
  const { day } = useDates();
  return (
    <li className="flex flex-col gap-1 border-b border-line py-3 last:border-0">
      <span className="flex flex-wrap items-center justify-between gap-x-4">
        <span className="font-semibold">{review.name || t("offerSomebody")}</span>
        <Stars count={review.rating} />
      </span>
      {review.comment && <span className="wrap-anywhere whitespace-pre-line">{review.comment}</span>}
      <span className="text-sm text-muted">{day(review.at.slice(0, 10))}</span>
    </li>
  );
}

function Reviews({ reviews }: { reviews: Review[] }) {
  const { t } = useTranslation();
  return (
    <Panel title={t("rateReviews")}>
      {reviews.length === 0 ? (
        <p className="text-muted">{t("rateNone")}</p>
      ) : (
        <ul className="flex flex-col">
          {reviews.map((review) => (
            <ReviewRow key={review.id} review={review} />
          ))}
        </ul>
      )}
    </Panel>
  );
}

/** For both people of a finished booking. What was written stays, so the page shows it afterwards. */
export function RatePage({ side }: { side: "passenger" | "owner" }) {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const { name } = usePlaceName();
  const { id = "" } = useParams();
  const { data, error, isFetching, refetch } = useQuery({
    queryKey: ["car-review", id],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/car-sharing/bookings/{id}/review", { params: { path: { id } }, signal })).data,
    retry: false,
  });
  if (!data) return <Waiting error={isFetching ? undefined : error} retry={refetch} own={errors} />;
  return (
    <div className="mx-auto flex w-full max-w-2xl flex-col gap-5">
      <h1 className="text-2xl font-bold">
        {side === "owner" ? t("rateWho", { name: data.name || t("offerSomebody") }) : t("rateTitle")}
        <span className="block text-base font-normal text-muted">
          {t("findTitle", { from: name(data.from), to: name(data.to) })}, {dayTime(data.departsAt)}
        </span>
        {side === "passenger" && <span className="block text-base font-normal text-muted">{data.name}</span>}
      </h1>
      {data.until ? <Form id={id} side={side} until={data.until} /> : <Written reviews={data} />}
      <Link to={side === "owner" ? "/share-your-car/reviews" : `/car-bookings/${id}`} className={link}>
        {t(side === "owner" ? "rateReviews" : "mineDetails")}
      </Link>
    </div>
  );
}

function Written({ reviews: { mine, theirs } }: { reviews: OfBooking }) {
  const { t } = useTranslation();
  return (
    <>
      {mine ? (
        <Panel title={t("rateMine")}>
          <Stars count={mine.rating} />
          {mine.comment && <p className="wrap-anywhere whitespace-pre-line">{mine.comment}</p>}
        </Panel>
      ) : (
        <p>{t("rateOver")}</p>
      )}
      <Panel title={t("rateTheirs")}>
        {theirs ? (
          <>
            <Stars count={theirs.rating} />
            {theirs.comment && <p className="wrap-anywhere whitespace-pre-line">{theirs.comment}</p>}
          </>
        ) : (
          <p className="text-muted">
            {t("rateTheirsNone")} {mine && t("rateBoth")}
          </p>
        )}
      </Panel>
    </>
  );
}

function Form({ id, side, until }: { id: string; side: "passenger" | "owner"; until: string }) {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const queries = useQueryClient();
  const [stars, setStars] = useState(0);
  const [text, setText] = useState("");
  const send = useMutation({
    mutationFn: async () =>
      (await api.POST("/api/v1/car-sharing/bookings/{id}/review", { params: { path: { id } }, body: { rating: stars, ...(text.trim() && { comment: text.trim() }) } })).data,
    onSuccess: (data) => {
      queries.setQueryData(["car-review", id], data);
      return Promise.all([queries.invalidateQueries({ queryKey: ["car-bookings"] }), queries.invalidateQueries({ queryKey: ["car-reviews"] })]);
    },
    // Written on another device, or too late.
    onError: () => queries.invalidateQueries({ queryKey: ["car-review", id] }),
  });
  const word = words[stars - 1];
  return (
    <form
      className="flex flex-col gap-5"
      onSubmit={(event) => {
        event.preventDefault();
        send.mutate();
      }}
    >
      <Card className="flex flex-col items-center gap-3">
        <fieldset className="flex">
          <legend className="sr-only">{t("rateChoose")}</legend>
          {words.map((label, index) => (
            <label key={label} className="flex size-14 cursor-pointer items-center justify-center rounded-xl has-focus-visible:outline-3 has-focus-visible:outline-blue">
              <input
                type="radio"
                name="stars"
                className="sr-only"
                aria-label={`${t("rateStars", { stars: index + 1 })}, ${t(label)}`}
                checked={stars === index + 1}
                onChange={() => setStars(index + 1)}
              />
              <span aria-hidden className={cn("text-5xl leading-none", index < stars ? "text-orange" : "text-muted")}>
                {index < stars ? "★" : "☆"}
              </span>
            </label>
          ))}
        </fieldset>
        <p className="text-lg font-semibold">{t(word ?? "rateChoose")}</p>
      </Card>
      <Field label={t("rateMore")}>
        {(props) => (
          <textarea {...props} className="min-h-28 w-full rounded-xl border border-line bg-surface p-3" maxLength={1000} value={text} onChange={(event) => setText(event.target.value)} />
        )}
      </Field>
      <p className="rounded-2xl bg-blue/10 p-4">
        {t("rateBoth")} {t("rateUntil", { time: dayTime(until) })}
      </p>
      <Failure error={send.error} own={errors} />
      <Button type="submit" disabled={!stars || send.isPending}>
        {t("rateSend")}
      </Button>
      {side === "passenger" && (
        <Link to={`/car-bookings/${id}/report`} className="inline-flex min-h-11 items-center self-start font-semibold text-danger underline">
          {t("rateInstead")}
        </Link>
      )}
    </form>
  );
}

export const useMyReviews = () =>
  useQuery({
    queryKey: ["car-reviews"],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/car-sharing/owner/reviews", { signal })).data,
    retry: false,
  });

/** What passengers wrote about this owner, and whom the owner can rate. */
export function MyReviewsPage() {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const { data, error, isFetching, refetch } = useMyReviews();
  if (!data) return <Waiting error={isFetching ? undefined : error} retry={refetch} own={{ NO_COMPANY: "errorRideUnregistered" }} />;
  return (
    <div className="mx-auto flex w-full max-w-2xl flex-col gap-5">
      <h1 className="text-2xl font-bold">{t("rateReviews")}</h1>
      {data.rating && (
        <Card className="flex flex-wrap items-center gap-x-8 gap-y-3">
          <span className="flex flex-col">
            <span className="text-sm text-muted">{t("rateYours")}</span>
            <span className="text-xl font-bold">
              <RatingText rating={data.rating} />
            </span>
          </span>
          <ul className="flex flex-col text-sm">
            {data.stars
              .map((count, index) => ({ label: words[index], count }))
              .filter((row) => row.count > 0)
              .reverse()
              .map(({ label, count }) => label && <li key={label}>{`${t(label)}: ${count}`}</li>)}
          </ul>
        </Card>
      )}
      {data.toRate.length > 0 && (
        <Panel title={t("rateTurn")}>
          <ul className="flex flex-col">
            {data.toRate.map((one) => (
              <li key={one.bookingId} className="flex flex-wrap items-center justify-between gap-3 border-b border-line py-2 last:border-0">
                <span className="flex flex-col">
                  <span className="font-semibold">{one.name || t("offerSomebody")}</span>
                  <span className="text-sm text-muted">{dayTime(one.departsAt)}</span>
                </span>
                <Button asChild variant="outline">
                  <Link to={`/share-your-car/reviews/${one.bookingId}`}>{t("rateWho", { name: one.name || t("offerSomebody") })}</Link>
                </Button>
              </li>
            ))}
          </ul>
        </Panel>
      )}
      <Reviews reviews={data.reviews} />
      <Link to="/share-your-car/trips" className={link}>
        {t("rideMine")}
      </Link>
    </div>
  );
}

/** Before somebody books. The link comes from the car, so the search stays in it. */
export function OwnerProfilePage() {
  const { t } = useTranslation();
  const { day } = useDates();
  const { id = "" } = useParams();
  const [params] = useSearchParams();
  const { data, error, isFetching, refetch } = useQuery({
    queryKey: ["car-owner-profile", id],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/car-sharing/trips/{id}/owner", { params: { path: { id } }, signal })).data,
    retry: false,
  });
  if (hasCode(error, "CAR_SHARING_CLOSED")) return <Closed />;
  if (!data) return <Waiting error={isFetching ? undefined : error} retry={refetch} own={{ TRIP_NOT_ON_SALE: "rideGone" }} />;
  const time = data.answerMinutes === undefined ? undefined : answerTime(data.answerMinutes);
  return (
    <div className="mx-auto flex w-full max-w-2xl flex-col gap-5">
      <div className="flex items-center gap-4">
        <OwnerFace name={data.name} trip={id} />
        <h1 className="text-2xl font-bold">
          {data.name}
          <span className="block text-base font-normal text-muted">{t("rideSince", { date: day(data.since) })}</span>
        </h1>
      </div>
      <Panel title={t("shareCarOwner")}>
        <Facts
          rows={[
            [t("rateRating"), data.rating ? t("rateFrom", { average: data.rating.average.toFixed(1), count: data.rating.count }) : t("rateNone")],
            [t("profileFinished"), String(data.tripsFinished)],
            [t("profileCancelled"), String(data.tripsCancelled)],
            [t("profileAnswers"), time && t(time.unit, { count: time.count })],
          ]}
        />
        <p>
          <span className="font-semibold">{t("rideCheckedByUs")}: </span>
          {t("rideCheckedList")}
        </p>
      </Panel>
      <Reviews reviews={data.reviews} />
      <Link to={`/cars/${id}?${params}`} className={link}>
        {t("profileBack")}
      </Link>
    </div>
  );
}
