import type { components } from "@marketplace/api-client";
import type { PillTone } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { api } from "@marketplace/web-core";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";

export type PriceOffer = components["schemas"]["CarPriceOffer"];
/** The two people of an offer. Each sees it on a page of their own. */
export type Side = "passenger" | "owner";

const keys = { passenger: ["car-price-offers"], owner: ["car-sharing-owner", "offers"] } as const;

/** The other side answers at any time, so open pages look again. */
const again = { refetchInterval: 15_000, retry: false } as const;

export const usePriceOffers = (side: Side) =>
  useQuery<PriceOffer[]>({
    queryKey: keys[side],
    queryFn: async ({ signal }) => (await (side === "owner" ? api.GET("/api/v1/car-sharing/owner/offers", { signal }) : api.GET("/api/v1/car-sharing/offers", { signal }))).data ?? [],
    ...again,
  });

export const usePriceOffer = (side: Side, id: string | null) =>
  useQuery<PriceOffer | null>({
    queryKey: [...keys[side], id],
    queryFn: async ({ signal }) => {
      const params = { path: { id: id ?? "" } };
      return (
        (await (side === "owner" ? api.GET("/api/v1/car-sharing/owner/offers/{id}", { params, signal }) : api.GET("/api/v1/car-sharing/offers/{id}", { params, signal }))).data ?? null
      );
    },
    enabled: id !== null,
    ...again,
  });

/** Saves a move, shows its result at once and loads the lists again. After a refusal the offer itself may have changed. */
export function useMove<Input = void>(side: Side, move: (input: Input) => Promise<{ data?: PriceOffer }>) {
  const queries = useQueryClient();
  return useMutation({
    mutationFn: async (input: Input) => (await move(input)).data,
    onSuccess: (offer) => offer && queries.setQueryData([...keys[side], offer.id], offer),
    onSettled: () => queries.invalidateQueries({ queryKey: keys[side] }),
  });
}

export const isAgreed = (offer: PriceOffer) => offer.status === "ACCEPTED" && !offer.bookingId;
const isOpen = (offer: PriceOffer) => offer.status === "SENT" || offer.status === "COUNTERED" || isAgreed(offer);
/** Whether this side has to do something now. */
export const waitsFor = (offer: PriceOffer, side: Side) => (side === "owner" ? offer.status === "SENT" : offer.status === "COUNTERED" || isAgreed(offer));

export function offerState(offer: PriceOffer, side: Side): [MessageKey, PillTone] {
  if (offer.bookingId) return ["seatBooked", "good"];
  switch (offer.status) {
    case "SENT":
    case "COUNTERED":
      return waitsFor(offer, side) ? ["offerYourTurn", "wait"] : ["offerWaiting", "plain"];
    case "ACCEPTED":
      return ["offerAgreed", "good"];
    case "REFUSED":
      return ["offerRefused", "bad"];
    case "WITHDRAWN":
      return ["offerWithdrawn", "plain"];
    case "EXPIRED":
      return ["offerExpired", "plain"];
  }
}

export const openFor = (offers: PriceOffer[] | undefined, tripId: string) => offers?.find((offer) => offer.tripId === tripId && isOpen(offer));

export const offerErrors = {
  OFFER_OUT_OF_RANGE: "errorOfferRange",
  OFFER_EXISTS: "errorOfferExists",
  TOO_MANY_OFFERS: "errorOfferMany",
  NOT_ENOUGH_SEATS: "errorOfferSeats",
  NOT_YOUR_TURN: "errorOfferTurn",
  NO_MORE_COUNTER_OFFERS: "offerLastWord",
  OFFER_EXPIRED: "errorOfferOver",
  OFFER_CLOSED: "errorOfferOver",
  OFFER_BOOKED: "errorOfferBooked",
  OFFER_NOT_FOUND: "notFoundTitle",
  NEGOTIATION_CLOSED: "errorOfferFixed",
  PRICE_CHANGED: "errorOfferChanged",
  OWN_TRIP: "errorOfferOwn",
  TRIP_NOT_ON_SALE: "rideGone",
  CAR_SHARING_BARRED: "errorRideBarred",
  CAR_SHARING_CLOSED: "rideClosedTitle",
  COMPANY_SUSPENDED: "errorSuspended",
} as const satisfies Record<string, MessageKey>;
