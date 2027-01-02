import { Button, Panel } from "@marketplace/design-system";
import { parseMobileNumber } from "@marketplace/shared-types";
import { api, Failure, Field, usePlaceName, Waiting } from "@marketplace/web-core";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { type SyntheticEvent, useState } from "react";
import { useTranslation } from "react-i18next";
import { Navigate, useNavigate, useParams, useSearchParams } from "react-router";
import { Stops } from "../checkout-page";
import { type Gender, GenderChoice } from "../gender-choice";
import { carBookingErrors, dropoffs, type OfferDetail, pickups } from "./rides";
import { useCarOffer } from "./use-rides";

interface Traveller {
  name: string;
  phone: string;
  gender?: Gender;
}

/** Where the passengers get on and off, and who they are. After this the seats are held. */
export function CarCheckoutPage() {
  const { id = "" } = useParams();
  const [params] = useSearchParams();
  const { data, error, isFetching, refetch } = useCarOffer(id);
  const me = useQuery({ queryKey: ["me"], queryFn: async ({ signal }) => (await api.GET("/api/v1/me", { signal })).data });
  if (!data || !me.data) {
    const failed = isFetching || me.isFetching ? undefined : (error ?? me.error);
    return <Waiting error={failed} retry={() => Promise.all([refetch(), me.refetch()])} own={carBookingErrors} />;
  }
  const asked = (params.get("seats") ?? "").split(",").map(Number);
  const seats = data.seats.filter((seat) => asked.includes(seat.seatNo));
  if (seats.length === 0) return <Navigate to={`/cars/${id}?${params}`} replace />;
  return <Checkout detail={data} seats={seats} me={{ name: me.data.fullName ?? "", phone: me.data.phone ?? "" }} />;
}

function Checkout({ detail, seats, me }: { detail: OfferDetail; seats: OfferDetail["seats"]; me: Traveller }) {
  const { t } = useTranslation();
  const { name } = usePlaceName();
  const go = useNavigate();
  const queries = useQueryClient();
  const [params] = useSearchParams();
  const women = detail.offer.wishes.includes("WOMEN_ONLY");
  const [on, setOn] = useState((pickups(detail).find((stop) => stop.id === params.get("on")) ?? detail.offer.pickup).id);
  const [off, setOff] = useState((dropoffs(detail).find((stop) => stop.id === params.get("off")) ?? detail.offer.dropoff).id);
  const [people, setPeople] = useState<Traveller[]>(() => seats.map((_, i) => (i === 0 ? me : { name: "", phone: "" })));
  // What this person saw when the page opened. The server refuses any other price than the published one.
  const [price] = useState(detail.offer.seatPrice);
  const [checked, setChecked] = useState(false);
  // One key for each version of the form, so that a second click or a lost answer cannot book twice.
  const [key, setKey] = useState(() => crypto.randomUUID());
  const fresh = () => setKey(crypto.randomUUID());
  const book = useMutation({
    mutationFn: async () =>
      (
        await api.POST("/api/v1/car-sharing/bookings", {
          params: { header: { "Idempotency-Key": key } },
          body: {
            tripId: detail.offer.id,
            pickupStopId: on,
            dropoffStopId: off,
            seatPrice: price,
            passengers: seats.map((seat, i) => ({ seatNo: seat.seatNo, fullName: people[i]?.name.trim() ?? "", phone: parseMobileNumber(people[i]?.phone ?? "") ?? "", gender: people[i]?.gender ?? "UNDISCLOSED" })),
          },
        })
      ).data,
    onSuccess: (booking) => {
      if (!booking) return;
      queries.setQueryData(["car-bookings", booking.id], booking);
      void queries.invalidateQueries({ queryKey: ["car-bookings"], exact: true });
      void go(`/car-bookings/${booking.id}/pay`, { replace: true });
    },
    onError: () => {
      fresh();
      void queries.invalidateQueries({ queryKey: ["car-offer", detail.offer.id] });
    },
  });
  const change = (index: number, part: Partial<Traveller>) => {
    fresh();
    setPeople(people.map((person, i) => (i === index ? { ...person, ...part } : person)));
  };
  const onAt = detail.stops.findIndex((stop) => stop.id === on);
  const later = dropoffs(detail).filter((stop) => detail.stops.indexOf(stop) > onAt);
  const womanNeeded = (index: number) => people[index]?.gender !== "FEMALE" && (women ? "rideAllWomenNeeded" : seats[index]?.ladies && "whoWomanNeeded");
  const wrong = people.some((person, i) => !person.name.trim() || !parseMobileNumber(person.phone) || !person.gender || womanNeeded(i));
  const submit = (event: SyntheticEvent) => {
    event.preventDefault();
    setChecked(true);
    if (!wrong) book.mutate();
  };
  const chooseOn = (id: string) => {
    fresh();
    setOn(id);
    // Nobody gets off before getting on.
    if (detail.stops.findIndex((stop) => stop.id === off) <= detail.stops.findIndex((stop) => stop.id === id)) setOff(detail.stops.at(-1)?.id ?? off);
  };
  return (
    <form noValidate onSubmit={submit} className="mx-auto flex w-full max-w-2xl flex-col gap-5">
      <h1 className="text-2xl font-bold">{t("stopsTitle")}</h1>
      <Stops title={t("stopsPickup")} stops={pickups(detail)} value={on} onChange={chooseOn} name={name} />
      <Stops
        title={t("stopsDropoff")}
        stops={later}
        value={off}
        onChange={(id) => {
          fresh();
          setOff(id);
        }}
        name={name}
      />
      <h2 className="text-2xl font-bold">{t("whoTitle")}</h2>
      {seats.map((seat, i) => {
        const person = people[i] ?? me;
        const needed = womanNeeded(i);
        return (
          <Panel key={seat.seatNo} title={t("seatOne", { label: seat.label })}>
            <Field label={t("fullName")} autoComplete={i === 0 ? "name" : "off"} maxLength={100} value={person.name} onChange={(event) => change(i, { name: event.target.value })} error={checked && !person.name.trim() ? t("errorFullName") : undefined} />
            <Field label={t("phoneNumber")} type="tel" autoComplete={i === 0 ? "tel" : "off"} value={person.phone} onChange={(event) => change(i, { phone: event.target.value })} error={checked && !parseMobileNumber(person.phone) ? t("errorPhone") : undefined} />
            <GenderChoice
              name={`gender-${seat.seatNo}`}
              value={person.gender}
              onChange={(gender) => change(i, { gender })}
              error={!checked ? undefined : !person.gender ? t("errorGender") : needed ? t(needed) : undefined}
            />
          </Panel>
        );
      })}
      <p className="text-sm text-muted">{t("rideNames")}</p>
      <Failure error={book.error} own={carBookingErrors} />
      <div className="flex flex-wrap gap-3">
        <Button type="submit" disabled={book.isPending} className="flex-1">
          {t("whoPay")}
        </Button>
        <Button variant="outline" onClick={() => void go(`/cars/${detail.offer.id}?${params}`)}>
          {t("payChooseAgain")}
        </Button>
      </div>
    </form>
  );
}
