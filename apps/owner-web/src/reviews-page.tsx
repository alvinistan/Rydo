import type { components } from "@marketplace/api-client";
import { Button, Card, Panel, Pill } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { api, praiseNames, useCompany, useDates, usePlaceName, Waiting } from "@marketplace/web-core";
import { useQuery } from "@tanstack/react-query";
import { useState } from "react";
import { useTranslation } from "react-i18next";
import { NoCompany } from "./no-company";

type Review = components["schemas"]["CompanyReview"];

const filters = [
  { key: "all", label: "ownReviewsAll", fits: () => true },
  { key: "5", label: "ownReviewsStars", stars: 5, fits: (one: Review) => one.rating === 5 },
  { key: "4", label: "ownReviewsStars", stars: 4, fits: (one: Review) => one.rating === 4 },
  { key: "low", label: "ownReviewsLow", fits: (one: Review) => one.rating < 4 },
] as const satisfies readonly { key: string; label: MessageKey; stars?: number; fits: (one: Review) => boolean }[];

/** What passengers say about the own company. */
export function ReviewsPage() {
  const { t, i18n } = useTranslation();
  const company = useCompany();
  const [chosen, setChosen] = useState<string>("all");
  const { data, error, refetch } = useQuery({
    queryKey: ["own-reviews"],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/owner/reviews", { signal })).data,
    enabled: Boolean(company.data),
  });
  if (company.data === null) return <NoCompany />;
  if (!data) return <Waiting error={company.error ?? error} retry={() => (company.data ? refetch() : company.refetch())} />;
  const average = new Intl.NumberFormat(i18n.language, { minimumFractionDigits: 1, maximumFractionDigits: 1 });
  const shown = data.reviews.filter((filters.find((one) => one.key === chosen) ?? filters[0]).fits);
  const most = Math.max(1, ...data.stars);
  return (
    <div className="flex max-w-6xl flex-col gap-5">
      <h1 className="text-2xl font-bold">{t("ownReviews")}</h1>
      <div className="flex flex-wrap items-start gap-5">
        <div className="flex min-w-0 flex-[2_1_420px] flex-col gap-4">
          <div className="flex flex-wrap gap-3">
            {filters.map((one) => (
              <Button key={one.key} variant={one.key === chosen ? "primary" : "outline"} aria-pressed={one.key === chosen} onClick={() => setChosen(one.key)}>
                {t(one.label, { stars: "stars" in one ? one.stars : 0 })}
              </Button>
            ))}
          </div>
          <Panel title={t("ownReviewsNewest")}>
            {shown.length === 0 ? (
              <p className="text-muted">{t("ownReviewsNone")}</p>
            ) : (
              <ul className="flex flex-col divide-y divide-line">
                {shown.map((review) => (
                  <li key={review.id} className="py-4 first:pt-0 last:pb-0">
                    <Item review={review} />
                  </li>
                ))}
              </ul>
            )}
          </Panel>
        </div>
        <div className="flex min-w-0 flex-[1_1_300px] flex-col gap-5">
          <Panel title={t("ownReviewsRating")}>
            {data.rating ? (
              <p className="text-xl font-bold">{t(data.rating.reviews === 1 ? "vanRateTrip" : "vanRateTrips", { average: average.format(data.rating.average), count: data.rating.reviews })}</p>
            ) : (
              <p className="text-muted">{t("vanRateNone")}</p>
            )}
            <dl className="flex flex-col gap-2">
              {[5, 4, 3, 2, 1].map((stars) => {
                const count = data.stars[stars - 1] ?? 0;
                return (
                  <div key={stars} className="flex items-center gap-3">
                    <dt className="w-40 shrink-0 text-sm font-semibold">{t("vanRateOf5", { stars })}</dt>
                    <dd className="flex flex-1 items-center gap-3">
                      <span aria-hidden className="h-2 flex-1 rounded-full bg-line">
                        <span className="block h-2 rounded-full bg-orange" style={{ width: `${(count / most) * 100}%` }} />
                      </span>
                      <span className="w-8 text-right text-sm">{count}</span>
                    </dd>
                  </div>
                );
              })}
            </dl>
          </Panel>
          {data.vans.length > 0 && (
            <Panel title={t("ownReviewsVans")}>
              <ul className="flex flex-col divide-y divide-line">
                {data.vans.map((van) => (
                  <li key={van.registrationNumber} className="flex flex-wrap justify-between gap-x-4 gap-y-1 py-3 first:pt-0 last:pb-0">
                    <span className="font-semibold">{van.registrationNumber}</span>
                    <span>{t(van.reviews === 1 ? "vanRateTrip" : "vanRateTrips", { average: average.format(van.average), count: van.reviews })}</span>
                  </li>
                ))}
              </ul>
            </Panel>
          )}
          <Card className="flex flex-col gap-2 p-5">
            <h2 className="text-lg font-bold">{t("ownReviewsHow")}</h2>
            <p className="text-muted">{t("ownReviewsHowText")}</p>
          </Card>
        </div>
      </div>
    </div>
  );
}

function Item({ review }: { review: Review }) {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const { name } = usePlaceName();
  return (
    <div className="flex flex-col gap-1.5">
      <div className="flex flex-wrap items-center justify-between gap-x-4 gap-y-1">
        <span className="font-semibold">{`${t("vanRateOf5", { stars: review.rating })} · ${review.author || t("vanRateSomebody")}`}</span>
        <span className="text-sm text-muted">{`${name(review.from)} → ${name(review.to)}, ${dayTime(review.departsAt)}`}</span>
      </div>
      {review.praise.length > 0 && (
        <p className="flex flex-wrap gap-2">
          {review.praise.map((one) => (
            <Pill key={one} tone="plain">
              {t(praiseNames[one])}
            </Pill>
          ))}
        </p>
      )}
      <p className={review.comment ? "wrap-anywhere" : "text-muted"}>{review.comment ?? t("ownReviewsNoComment")}</p>
      <p className="text-sm text-muted">{[review.registrationNumber, review.driver].filter(Boolean).join(", ")}</p>
    </div>
  );
}
