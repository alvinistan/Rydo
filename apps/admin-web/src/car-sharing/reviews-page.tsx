import type { components } from "@marketplace/api-client";
import { Button, Card, Pill } from "@marketplace/design-system";
import { api, Failure, Field, useDates, Waiting } from "@marketplace/web-core";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { useState } from "react";
import { useTranslation } from "react-i18next";
import { Link } from "react-router";
import { bookingPath } from "../booking-path";

type Review = components["schemas"]["AdminCarReview"];

const errors = { FORBIDDEN: "errorAdminOnly" } as const;

/** What passengers and car owners wrote about each other. The team can only hide it, never change it. */
export function ReviewsPage() {
  const { t } = useTranslation();
  const [low, setLow] = useState(false);
  const { data, error, refetch } = useQuery({
    queryKey: ["car-reviews", low],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/admin/car-sharing/reviews", { params: { query: { low } }, signal })).data,
    retry: false,
  });
  return (
    <div className="flex max-w-4xl flex-col gap-5">
      <h1 className="text-2xl font-bold">{t("adminCarReviews")}</h1>
      <p className="text-muted">{t("adminCarReviewsHelp")}</p>
      <label className="flex min-h-11 items-center gap-3 self-start font-semibold">
        <input type="checkbox" className="size-5 accent-blue" checked={low} onChange={(event) => setLow(event.target.checked)} />
        {t("adminCarReviewsLow")}
      </label>
      {!data ? (
        <Waiting part error={error} retry={refetch} own={errors} />
      ) : data.length === 0 ? (
        <p className="text-muted">{t("adminCarReviewsNone")}</p>
      ) : (
        <ul className="flex flex-col gap-3">
          {data.map((review) => (
            <li key={review.id}>
              <ReviewCard review={review} />
            </li>
          ))}
        </ul>
      )}
    </div>
  );
}

function ReviewCard({ review }: { review: Review }) {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const queries = useQueryClient();
  const [reason, setReason] = useState<string>();
  const params = { path: { id: review.id } };
  const change = useMutation({
    mutationFn: async () =>
      review.hiddenReason ? api.POST("/api/v1/admin/car-sharing/reviews/{id}/show", { params }) : api.POST("/api/v1/admin/car-sharing/reviews/{id}/hide", { params, body: { reason: reason ?? "" } }),
    onSuccess: () => {
      setReason(undefined);
      return queries.invalidateQueries({ queryKey: ["car-reviews"] });
    },
  });
  const title = t(review.about === "OWNER" ? "adminCarReviewOwner" : "adminCarReviewPassenger", { author: review.author, person: review.person });
  return (
    <Card className="flex flex-col gap-2 p-5">
      <div className="flex flex-wrap items-center justify-between gap-x-4 gap-y-2">
        <h2 className="font-bold">{title}</h2>
        <span className="flex flex-wrap items-center gap-2">
          {review.hiddenReason ? <Pill tone="bad">{t("adminCarReviewHidden")}</Pill> : !review.open && <Pill tone="wait">{t("adminCarReviewWaits")}</Pill>}
          <span role="img" aria-label={t("rateStars", { stars: review.rating })} className="text-lg text-orange-text">
            {"★".repeat(review.rating)}
            {"☆".repeat(5 - review.rating)}
          </span>
        </span>
      </div>
      {review.comment && <p className="wrap-anywhere whitespace-pre-line">{review.comment}</p>}
      {review.hiddenReason && <p className="wrap-anywhere text-danger">{review.hiddenReason}</p>}
      <p className="flex flex-wrap items-center gap-x-4 text-sm text-muted">
        <Link to={bookingPath(review.booking)} className="inline-flex min-h-11 items-center text-blue-dark underline">
          {review.booking}
        </Link>
        <span>{dayTime(review.at)}</span>
        <Link to={`/car-owners/${review.ownerId}`} className="inline-flex min-h-11 items-center text-blue-dark underline">
          {t("shareCarOwner")}
        </Link>
      </p>
      <Failure error={change.error} own={errors} />
      {review.hiddenReason ? (
        <Button variant="outline" className="self-start" aria-label={`${t("adminCarReviewShow")}: ${title}`} disabled={change.isPending} onClick={() => change.mutate()}>
          {t("adminCarReviewShow")}
        </Button>
      ) : reason === undefined ? (
        <Button variant="outline" className="self-start" aria-label={`${t("adminCarReviewHide")}: ${title}`} onClick={() => setReason("")}>
          {t("adminCarReviewHide")}
        </Button>
      ) : (
        <form
          className="flex flex-col gap-3"
          onSubmit={(event) => {
            event.preventDefault();
            change.mutate();
          }}
        >
          <Field label={t("adminCarReviewReason")} maxLength={500} value={reason} onChange={(event) => setReason(event.target.value)} />
          <div className="flex flex-wrap gap-3">
            <Button type="submit" disabled={!reason.trim() || change.isPending}>
              {t("adminCarReviewHide")}
            </Button>
            <Button variant="outline" onClick={() => setReason(undefined)}>
              {t("actionCancel")}
            </Button>
          </div>
        </form>
      )}
    </Card>
  );
}
