import { Button, Card, MessagePage } from "@marketplace/design-system";
import { api, Failure, hasCode, Waiting } from "@marketplace/web-core";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { useState } from "react";
import { useTranslation } from "react-i18next";
import { Link, useLocation, useParams } from "react-router";
import { LiveTrip } from "./live-trip";
import { useLiveTrip } from "./use-live-trip";

/** Where the van of an own booking is. */
export function TrackPage() {
  const { t } = useTranslation();
  const { id = "" } = useParams();
  const { data, error, isFetching, refetch } = useLiveTrip(id, async (signal) => (await api.GET("/api/v1/bookings/{id}/tracking", { params: { path: { id } }, signal })).data);
  if (!data) return <Waiting error={isFetching ? undefined : error} retry={refetch} />;
  return (
    <div className="mx-auto flex w-full max-w-2xl flex-col gap-5">
      <h1 className="text-3xl font-bold">{t(data.now.state === "ON_THE_ROAD" ? "trackTitle" : "trackShow")}</h1>
      <LiveTrip trip={data} />
      {data.now.state !== "ENDED" && <Share booking={id} />}
      <Button variant="outline" asChild>
        <Link to={`/bookings/${id}`}>{t("mineDetails")}</Link>
      </Button>
    </div>
  );
}

function Share({ booking }: { booking: string }) {
  const { t } = useTranslation();
  const [copied, setCopied] = useState(false);
  const path = { params: { path: { id: booking } } };
  const key = ["share", booking];
  const { data } = useQuery({ queryKey: key, queryFn: async ({ signal }) => (await api.GET("/api/v1/bookings/{id}/share", { ...path, signal })).data });
  const client = useQueryClient();
  const change = useMutation({
    mutationFn: async (open: boolean) => {
      const answer = open ? (await api.POST("/api/v1/bookings/{id}/share", path)).data : undefined;
      if (!open) await api.DELETE("/api/v1/bookings/{id}/share", path);
      client.setQueryData(key, answer ?? {});
    },
    onError: () => client.invalidateQueries({ queryKey: key }),
  });
  const link = data?.link;
  return (
    <Card className="flex flex-col items-start gap-3">
      <h2 className="text-xl font-bold">{t("shareFamily")}</h2>
      <p className="text-muted">{t("shareTripHelp")}</p>
      {link ? (
        <div className="flex flex-wrap gap-3">
          <Button onClick={() => void navigator.clipboard.writeText(link).then(() => setCopied(true))}>{t(copied ? "shareTripCopied" : "shareTripCopy")}</Button>
          <Button
            variant="outline"
            disabled={change.isPending}
            onClick={() => {
              setCopied(false);
              change.mutate(false);
            }}
          >
            {t("shareTripStop")}
          </Button>
        </div>
      ) : (
        <Button disabled={!data || change.isPending} onClick={() => change.mutate(true)}>
          {t("shareTripStart")}
        </Button>
      )}
      <Failure error={change.error} />
    </Card>
  );
}

/** For family and friends with a link, without a login. The secret stands behind the #, which browsers do not send to servers. */
export function FollowPage() {
  const { t } = useTranslation();
  const token = useLocation().hash.slice(1);
  const { data, error, isFetching, refetch } = useLiveTrip(`shared ${token}`, async (signal) => (await api.POST("/api/v1/tracking/shared", { body: { token }, signal })).data);
  if (!token || hasCode(error, "SHARE_NOT_FOUND")) return <MessagePage title={t("followGone")} />;
  if (!data) return <Waiting error={isFetching ? undefined : error} retry={refetch} />;
  return (
    <div className="mx-auto flex w-full max-w-2xl flex-col gap-5">
      <h1 className="text-3xl font-bold">{t("followTitle")}</h1>
      <LiveTrip trip={data} />
    </div>
  );
}
