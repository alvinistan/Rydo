import type { components } from "@marketplace/api-client";
import { Button, Card, Pill } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { api, Failure, Field, useDates, usePlaceName, Waiting } from "@marketplace/web-core";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { useState } from "react";
import { useTranslation } from "react-i18next";

type Review = components["schemas"]["AdminReview"];

const errors = { FORBIDDEN: "errorAdminOnly", REVIEW_NOT_FOUND: "notFoundTitle" } as const;

const praises = {
  ON_TIME: "vanRateOnTime",
  CLEAN_VAN: "vanRateCleanVan",
  SAFE_DRIVING: "vanRateSafeDriving",
  HELPFUL_DRIVER: "vanRateHelpfulDriver",
} as const satisfies Record<Review["praise"][number], MessageKey>;

/** Reviews of van trips. An admin can hide one, but never change its text. */
export function ReviewsPage() {
  const { t } = useTranslation();
  const [hidden, setHidden] = useState(false);
  const { data, error, refetch } = useQuery({
    queryKey: ["reviews", hidden],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/admin/reviews", { params: { query: { hidden } }, signal })).data ?? [],
    retry: false,
  });
  return (
    <div className="flex max-w-4xl flex-col gap-5">
      <h1 className="text-2xl font-bold">{t("adminReviews")}</h1>
      <p className="text-muted">{t("reviewsHelp")}</p>
      <div className="flex flex-wrap gap-3">
        {[false, true].map((one) => (
          <Button key={String(one)} variant={one === hidden ? "primary" : "outline"} aria-pressed={one === hidden} onClick={() => setHidden(one)}>
            {t(one ? "reviewsHidden" : "reviewsShown")}
          </Button>
        ))}
      </div>
      {!data && <Waiting part error={error} retry={refetch} own={errors} />}
      {data?.length === 0 && <p>{t("reviewsNone")}</p>}
      <ul className="flex flex-col gap-3">
        {data?.map((review) => (
          <li key={review.id}>
            <Item review={review} />
          </li>
        ))}
      </ul>
    </div>
  );
}

function Item({ review }: { review: Review }) {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const { name } = usePlaceName();
  const queries = useQueryClient();
  const [reason, setReason] = useState("");
  const decide = useMutation({
    mutationFn: () => api.POST("/api/v1/admin/reviews/{id}/decision", { params: { path: { id: review.id } }, body: { hidden: !review.hidden, reason: reason.trim() } }),
    onSettled: () => queries.invalidateQueries({ queryKey: ["reviews"] }),
  });
  return (
    <Card className="flex flex-col gap-3 p-5">
      <div className="flex flex-wrap items-center justify-between gap-2">
        <span className="font-semibold">{review.company}</span>
        <span className="font-semibold">{t("vanRateOf5", { stars: review.rating })}</span>
      </div>
      {review.praise.length > 0 && (
        <p className="flex flex-wrap gap-2">
          {review.praise.map((one) => (
            <Pill key={one} tone="plain">
              {t(praises[one])}
            </Pill>
          ))}
        </p>
      )}
      {review.comment && <p className="wrap-anywhere">{review.comment}</p>}
      <p className="text-sm text-muted">{[review.author || t("vanRateSomebody"), review.booking, `${name(review.from)} – ${name(review.to)}`, dayTime(review.departsAt)].join(" · ")}</p>
      <form
        className="flex flex-wrap items-end gap-3"
        onSubmit={(event) => {
          event.preventDefault();
          decide.mutate();
        }}
      >
        <Field label={t("reviewsReason")} maxLength={300} value={reason} onChange={(event) => setReason(event.target.value)} />
        <Button type="submit" variant="outline" disabled={!reason.trim() || decide.isPending}>
          {t(review.hidden ? "reviewsShow" : "reviewsHide")}
        </Button>
      </form>
      <Failure error={decide.error} own={errors} />
    </Card>
  );
}
