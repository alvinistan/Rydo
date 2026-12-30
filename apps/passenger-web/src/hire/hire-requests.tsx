import { Button, Card, Pill } from "@marketplace/design-system";
import { api, Failure } from "@marketplace/web-core";
import { useQuery } from "@tanstack/react-query";
import { useTranslation } from "react-i18next";
import { Link } from "react-router";
import { RouteLine } from "../route-line";

/** Requests that still wait for a price or for a decision. Accepted ones are bookings. */
export function HireRequests() {
  const { t } = useTranslation();
  const { data, error } = useQuery({
    queryKey: ["hire-requests"],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/private-hires/requests", { signal })).data ?? [],
  });
  const open = (data ?? []).filter((request) => request.status === "OPEN" && new Date(request.pricesUntil) > new Date());
  if (error) return <Failure error={error} />;
  if (open.length === 0) return null;
  return (
    <section className="flex flex-col gap-3">
      <h2 className="text-xl font-bold">{t("hireMine")}</h2>
      <ul className="flex flex-col gap-3">
        {open.map((request) => {
          const prices = request.quotes.filter((quote) => quote.status === "OFFERED" || quote.status === "ACCEPTED").length;
          return (
            <li key={request.id}>
              <Card className="flex flex-col items-start gap-3 p-5">
                <Pill tone={prices > 0 ? "good" : "wait"}>{prices > 0 ? t("hirePrices", { count: prices }) : t("hireOpen")}</Pill>
                <RouteLine on={{ place: request.from, at: request.departsAt }} off={{ place: request.to, at: request.arrivesAt }} />
                <Button asChild variant={prices > 0 ? "primary" : "outline"}>
                  <Link to={`/hire/${request.id}`}>{t("hireSee")}</Link>
                </Button>
              </Card>
            </li>
          );
        })}
      </ul>
    </section>
  );
}
