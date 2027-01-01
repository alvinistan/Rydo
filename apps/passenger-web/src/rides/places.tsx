import type { components } from "@marketplace/api-client";
import { Button, Card, Panel, Pill } from "@marketplace/design-system";
import { api, Failure, type Place, PlaceField, useChange, usePlaceName, Waiting } from "@marketplace/web-core";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { useState } from "react";
import { useTranslation } from "react-i18next";
import { Link, useParams, useSearchParams } from "react-router";
import { type Ride, rideErrors } from "./rides";
import { useCarOffer } from "./use-rides";

type Request = components["schemas"]["CarPlaceRequest"];

const states = { SENT: ["askPlaceSent", "wait"], ACCEPTED: ["askPlaceYes", "good"], REFUSED: ["askPlaceNo", "bad"] } as const;

function More({ request }: { request: Request }) {
  const { t } = useTranslation();
  return <span className="text-muted">{t("askPlaceMore", { km: request.extraKm, minutes: request.extraMinutes })}</span>;
}

function OnOrOff({ pickup, onChange }: { pickup: boolean; onChange: (pickup: boolean) => void }) {
  const { t } = useTranslation();
  return (
    <div className="flex flex-wrap gap-x-6">
      {([true, false] as const).map((on) => (
        <label key={String(on)} className="flex min-h-11 items-center gap-3">
          <input type="radio" name="place-use" className="size-5" checked={pickup === on} onChange={() => onChange(on)} />
          {t(on ? "askPlaceOn" : "askPlaceOff")}
        </label>
      ))}
    </div>
  );
}

/** A passenger asks the owner to stop at another place. When the owner agrees, it is a stop like the others. */
export function AskPlacePage() {
  const { t } = useTranslation();
  const { name } = usePlaceName();
  const { id = "" } = useParams();
  const [params] = useSearchParams();
  const [place, setPlace] = useState<Place>();
  const [pickup, setPickup] = useState(true);
  const queries = useQueryClient();
  const path = { params: { path: { id } } };
  const key = ["car-places", id];
  const offer = useCarOffer(id);
  const { data, error, refetch } = useQuery<Request[]>({
    queryKey: key,
    queryFn: async ({ signal }) => (await api.GET("/api/v1/car-sharing/trips/{id}/place-requests", { ...path, signal })).data ?? [],
    refetchInterval: 15_000,
    retry: false,
  });
  const ask = useMutation({
    mutationFn: async (placeId: string) => (await api.POST("/api/v1/car-sharing/trips/{id}/place-requests", { ...path, body: { placeId, pickup } })).data,
    onSuccess: (requests) => {
      queries.setQueryData(key, requests);
      setPlace(undefined);
    },
  });
  if (!data || !offer.data) return <Waiting error={error ?? offer.error} retry={() => Promise.all([refetch(), offer.refetch()])} own={rideErrors} />;
  const withStop = (request: Request) => {
    const next = new URLSearchParams(params);
    next.set(request.pickup ? "on" : "off", request.stopId ?? "");
    return `/cars/${id}?${next}`;
  };
  return (
    <div className="mx-auto flex w-full max-w-2xl flex-col gap-5">
      <Link to={`/cars/${id}?${params}`} className="inline-flex min-h-11 items-center self-start font-semibold text-blue-dark underline">
        {t("tripDetailsTitle")}
      </Link>
      <h1 className="text-2xl font-bold">{t("askPlaceLink")}</h1>
      <Card className="flex flex-col gap-4">
        <p>{t("askPlaceHelp", { km: offer.data.detourKm })}</p>
        <PlaceField label={t("askPlace")} value={place} onChange={setPlace} />
        <OnOrOff pickup={pickup} onChange={setPickup} />
        <Failure error={ask.error} own={rideErrors} />
        <Button className="self-start" disabled={!place || ask.isPending} onClick={() => place && ask.mutate(place.id)}>
          {t("askPlaceSend")}
        </Button>
      </Card>
      {data.map((request) => {
        const [text, tone] = states[request.status];
        return (
          <Card key={request.id} className="flex flex-col gap-2">
            <span className="flex flex-wrap items-center justify-between gap-3">
              <span className="text-lg font-semibold">{name(request.place)}</span>
              <Pill tone={tone}>{t(text)}</Pill>
            </span>
            <span>{t(request.pickup ? "askPlaceOn" : "askPlaceOff")}</span>
            <More request={request} />
            {request.stopId && (
              <Button asChild className="self-start">
                <Link to={withStop(request)}>{t("askPlaceUse")}</Link>
              </Button>
            )}
          </Card>
        );
      })}
    </div>
  );
}

/** What passengers ask for, and a stop that the owner adds without being asked. */
export function RidePlaces({ ride }: { ride: Ride }) {
  const { t } = useTranslation();
  const { name } = usePlaceName();
  const [adding, setAdding] = useState(false);
  const [place, setPlace] = useState<Place>();
  const [pickup, setPickup] = useState(true);
  const { data } = useQuery<Request[]>({
    // Under the key of the registration, so that every change of the owner loads it again.
    queryKey: ["car-sharing-owner", "trips", ride.id, "places"],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/car-sharing/owner/trips/{id}/place-requests", { params: { path: { id: ride.id } }, signal })).data ?? [],
    refetchInterval: 30_000,
    retry: false,
  });
  const answer = useChange(({ request, yes }: { request: string; yes: boolean }) => {
    const path = { params: { path: { id: ride.id, asked: request } } };
    return yes
      ? api.POST("/api/v1/car-sharing/owner/trips/{id}/place-requests/{asked}/accept", path)
      : api.POST("/api/v1/car-sharing/owner/trips/{id}/place-requests/{asked}/refuse", path);
  });
  const add = useChange((placeId: string) =>
    api.POST("/api/v1/car-sharing/owner/trips/{id}/stops", { params: { path: { id: ride.id } }, body: { placeId, pickup, dropoff: !pickup } }),
  );
  const open = data?.filter((request) => request.status === "SENT") ?? [];
  return (
    <Panel title={t(open.length > 0 ? "askPlaceOwner" : "askPlaceAdd")}>
      <Failure error={answer.error ?? add.error} own={rideErrors} />
      {open.map((request) => (
        <div key={request.id} className="flex flex-col gap-1 border-b border-line pb-3">
          <span className="font-semibold">{name(request.place)}</span>
          <span>{t(request.pickup ? "askPlaceWhoOn" : "askPlaceWhoOff", { name: request.name ?? t("offerSomebody") })}</span>
          <More request={request} />
          <span className="flex gap-3 pt-1">
            {[false, true].map((yes) => (
              <Button
                key={String(yes)}
                variant={yes ? "primary" : "outline"}
                aria-label={`${t(yes ? "yes" : "no")}: ${name(request.place)}`}
                disabled={answer.isPending}
                onClick={() => answer.mutate({ request: request.id, yes })}
              >
                {t(yes ? "yes" : "no")}
              </Button>
            ))}
          </span>
        </div>
      ))}
      <p className="text-muted">{t("askPlaceTimes")}</p>
      {adding ? (
        <>
          <PlaceField label={t("askPlace")} value={place} onChange={setPlace} />
          <OnOrOff pickup={pickup} onChange={setPickup} />
          <Button
            className="self-start"
            disabled={!place || add.isPending}
            onClick={() =>
              place &&
              add.mutate(place.id, {
                onSuccess: () => {
                  setPlace(undefined);
                  setAdding(false);
                },
              })
            }
          >
            {t("askPlaceAdd")}
          </Button>
        </>
      ) : (
        <Button variant="outline" className="self-start" onClick={() => setAdding(true)}>
          {t("askPlaceAdd")}
        </Button>
      )}
    </Panel>
  );
}
