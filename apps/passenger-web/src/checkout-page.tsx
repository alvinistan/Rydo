import { Button, cn, Panel } from "@marketplace/design-system";
import { parseMobileNumber } from "@marketplace/shared-types";
import { api, Failure, Field, useDates, usePlaceName, Waiting } from "@marketplace/web-core";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { type SyntheticEvent, useState } from "react";
import { useTranslation } from "react-i18next";
import { Navigate, useNavigate, useParams, useSearchParams } from "react-router";
import { bookingErrors, chosenStops, type Detail, type Seat, useOffer } from "./api";
import { readSearch, writeSearch } from "./search";

interface Traveller {
  name: string;
  phone: string;
  woman: boolean;
}

/** Where the passengers get on and off, and who they are. After this the seats are held. */
export function CheckoutPage() {
  const { id = "" } = useParams();
  const [params] = useSearchParams();
  const { data, error, isFetching, refetch } = useOffer(id);
  const me = useQuery({ queryKey: ["me"], queryFn: async ({ signal }) => (await api.GET("/api/v1/me", { signal })).data });
  if (!data || !me.data) return <Waiting error={isFetching || me.isFetching ? undefined : (error ?? me.error)} retry={() => Promise.all([refetch(), me.refetch()])} own={bookingErrors} />;
  const asked = (params.get("seats") ?? "").split(",").map(Number);
  const seats = data.seats.filter((seat) => asked.includes(seat.seatNo));
  if (seats.length === 0) return <Navigate to={`/trips/${id}?${params}`} replace />;
  return <Checkout detail={data} seats={seats} me={{ name: me.data.fullName ?? "", phone: me.data.phone ?? "", woman: false }} />;
}

function Checkout({ detail, seats, me }: { detail: Detail; seats: Seat[]; me: Traveller }) {
  const { t } = useTranslation();
  const { today } = useDates();
  const { name } = usePlaceName();
  const go = useNavigate();
  const queries = useQueryClient();
  const [params] = useSearchParams();
  const search = readSearch(params, today);
  const start = chosenStops(detail, params);
  const [on, setOn] = useState(start.on.id);
  const [off, setOff] = useState(start.off.id);
  const [people, setPeople] = useState<Traveller[]>(() => seats.map((_, i) => (i === 0 ? me : { name: "", phone: "", woman: false })));
  const [checked, setChecked] = useState(false);
  // One key for each version of the form, so that a second click or a lost answer cannot book twice.
  const [key, setKey] = useState(() => crypto.randomUUID());
  const book = useMutation({
    mutationFn: async () =>
      (
        await api.POST("/api/v1/bookings", {
          params: { header: { "Idempotency-Key": key } },
          body: {
            tripId: detail.offer.id,
            pickupStopId: on,
            dropoffStopId: off,
            passengers: seats.map((seat, i) => ({ seatNo: seat.seatNo, fullName: people[i]?.name.trim() ?? "", phone: parseMobileNumber(people[i]?.phone ?? "") ?? "", woman: people[i]?.woman ?? false })),
          },
        })
      ).data,
    onSuccess: (booking) => {
      if (!booking) return;
      queries.setQueryData(["booking", booking.id], booking);
      void queries.invalidateQueries({ queryKey: ["bookings"] });
      void go(`/bookings/${booking.id}/pay`, { replace: true });
    },
    onError: () => {
      setKey(crypto.randomUUID());
      void queries.invalidateQueries({ queryKey: ["offer", detail.offer.id] });
    },
  });
  const change = (index: number, part: Partial<Traveller>) => {
    setKey(crypto.randomUUID());
    setPeople(people.map((person, i) => (i === index ? { ...person, ...part } : person)));
  };
  const wrong = people.some((person, i) => !person.name.trim() || !parseMobileNumber(person.phone) || (seats[i]?.ladies && !person.woman));
  const submit = (event: SyntheticEvent) => {
    event.preventDefault();
    setChecked(true);
    if (!wrong) book.mutate();
  };
  return (
    <form noValidate onSubmit={submit} className="mx-auto flex w-full max-w-2xl flex-col gap-5">
      <h1 className="text-2xl font-bold">{t("stopsTitle")}</h1>
      <Stops title={t("stopsPickup")} stops={detail.stops.filter((stop) => stop.kind === "PICKUP")} value={on} onChange={(id) => { setKey(crypto.randomUUID()); setOn(id); }} name={name} />
      <Stops title={t("stopsDropoff")} stops={detail.stops.filter((stop) => stop.kind === "DROPOFF")} value={off} onChange={(id) => { setKey(crypto.randomUUID()); setOff(id); }} name={name} />
      <h2 className="text-2xl font-bold">{t("whoTitle")}</h2>
      {seats.map((seat, i) => {
        const person = people[i] ?? me;
        return (
          <Panel key={seat.seatNo} title={t("seatOne", { label: seat.label })}>
            <Field label={t("fullName")} autoComplete={i === 0 ? "name" : "off"} maxLength={100} value={person.name} onChange={(event) => change(i, { name: event.target.value })} error={checked && !person.name.trim() ? t("errorFullName") : undefined} />
            <Field label={t("phoneNumber")} type="tel" autoComplete={i === 0 ? "tel" : "off"} value={person.phone} onChange={(event) => change(i, { phone: event.target.value })} error={checked && !parseMobileNumber(person.phone) ? t("errorPhone") : undefined} />
            {seat.ladies && (
              <div className="flex flex-col gap-1">
                <label className="flex min-h-11 cursor-pointer items-center gap-3 font-semibold">
                  <input type="checkbox" checked={person.woman} onChange={(event) => change(i, { woman: event.target.checked })} className="size-6 shrink-0 accent-blue" />
                  {t("whoWoman")}
                </label>
                {checked && !person.woman && (
                  <p role="alert" className="text-sm text-danger">
                    {t("whoWomanNeeded")}
                  </p>
                )}
              </div>
            )}
          </Panel>
        );
      })}
      <p className="text-sm text-muted">{t("whoPrivacy")}</p>
      <Failure error={book.error} own={bookingErrors} />
      <div className="flex flex-wrap gap-3">
        <Button type="submit" disabled={book.isPending} className="flex-1">
          {t("whoPay")}
        </Button>
        <Button variant="outline" onClick={() => void go(`/trips/${detail.offer.id}?${writeSearch(search)}&on=${on}&off=${off}`)}>
          {t("payChooseAgain")}
        </Button>
      </div>
    </form>
  );
}

interface StopsProps {
  title: string;
  stops: Pick<Detail["stops"][number], "id" | "place" | "at">[];
  value: string;
  onChange: (id: string) => void;
  name: (place: Detail["stops"][number]["place"]) => string;
}

export function Stops({ title, stops, value, onChange, name }: StopsProps) {
  const { dayTime } = useDates();
  return (
    <fieldset className="flex flex-col gap-2">
      <legend className="mb-2 text-lg font-bold">{title}</legend>
      {stops.map((stop) => (
        <label key={stop.id} className={cn("flex min-h-14 cursor-pointer items-center gap-3 rounded-xl border-2 bg-surface px-4 py-2", stop.id === value ? "border-blue" : "border-line")}>
          <input type="radio" name={title} checked={stop.id === value} onChange={() => onChange(stop.id)} className="size-5 shrink-0 accent-blue" />
          <span className="flex-1 font-semibold">{name(stop.place)}</span>
          <span className="text-muted">{dayTime(stop.at)}</span>
        </label>
      ))}
    </fieldset>
  );
}
