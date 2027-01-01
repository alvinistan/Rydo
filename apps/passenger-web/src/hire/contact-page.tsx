import { Button, Card, Facts, Panel } from "@marketplace/design-system";
import { parseMobileNumber } from "@marketplace/shared-types";
import { api, Failure, Field, useDates, useMoney, Waiting } from "@marketplace/web-core";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { type SyntheticEvent, useState } from "react";
import { useTranslation } from "react-i18next";
import { Navigate, useNavigate, useParams, useSearchParams } from "react-router";
import { bookingErrors, chosenStops, useHireRequest, useOffer } from "../api";
import { RouteLine } from "../route-line";
import { MOST_PEOPLE, readSearch } from "../search";

interface Contact {
  fullName: string;
  phone: string;
  people: number;
  /** Missing when it is not said. */
  women: number | undefined;
  men: number | undefined;
}

/** After this the van is held, whether it has a fixed price or an owner named one. */
export function VanCheckoutPage() {
  const { id = "" } = useParams();
  const [params] = useSearchParams();
  const { today } = useDates();
  const { data, error, isFetching, refetch } = useOffer(id);
  // One key for this visit, so that a second click or a lost answer cannot book twice.
  const [key, setKey] = useState(() => crypto.randomUUID());
  if (!data) return <Waiting error={isFetching ? undefined : error} retry={refetch} own={bookingErrors} />;
  const { offer } = data;
  const { on, off } = chosenStops(data, params);
  return (
    <ContactForm
      on={on}
      off={off}
      vehicle={offer.vehicle}
      company={offer.company}
      price={offer.wholeVehiclePrice}
      people={{ start: readSearch(params, today).people, most: offer.seats }}
      onChange={() => setKey(crypto.randomUUID())}
      book={async (contact) =>
        (
          await api.POST("/api/v1/bookings/full-van", {
            params: { header: { "Idempotency-Key": key } },
            body: { tripId: id, pickupStopId: on.id, dropoffStopId: off.id, passengers: contact.people, fullName: contact.fullName, phone: contact.phone, women: contact.women, men: contact.men },
          })
        ).data?.id
      }
    />
  );
}

export function AcceptPage() {
  const { id = "", quoteId = "" } = useParams();
  const { data, error, isFetching, refetch } = useHireRequest(id);
  if (!data) return <Waiting error={isFetching ? undefined : error} retry={refetch} />;
  const quote = data.quotes.find((one) => one.id === quoteId);
  if (quote?.bookingId) return <Navigate to={`/bookings/${quote.bookingId}/pay`} replace />;
  if (quote?.status !== "OFFERED") return <Navigate to={`/hire/${id}`} replace />;
  return (
    <ContactForm
      on={{ place: data.from, at: data.departsAt }}
      off={{ place: data.to, at: data.arrivesAt }}
      vehicle={quote.vehicle}
      company={quote.company}
      price={quote.price}
      group={data.passengers}
      book={async ({ fullName, phone, women, men }) => (await api.POST("/api/v1/private-hires/quotes/{id}/accept", { params: { path: { id: quoteId } }, body: { fullName, phone, women, men } })).data?.bookingId}
    />
  );
}

interface Props {
  on: Parameters<typeof RouteLine>[0]["on"];
  off: Parameters<typeof RouteLine>[0]["off"];
  vehicle: string;
  company: string;
  price: number | undefined;
  /** Only where the number of passengers is not known yet. */
  people?: { start: number; most: number };
  /** Where it is known. */
  group?: number;
  onChange?: () => void;
  book: (contact: Contact) => Promise<string | undefined>;
}

/** NaN when it is not a number of people. */
const part = (text: string) => (text.trim() === "" ? undefined : /^\d+$/.test(text.trim()) ? Number(text) : Number.NaN);

function ContactForm(props: Props) {
  const me = useQuery({ queryKey: ["me"], queryFn: async ({ signal }) => (await api.GET("/api/v1/me", { signal })).data });
  if (!me.data) return <Waiting error={me.isFetching ? undefined : me.error} retry={me.refetch} />;
  return <Form {...props} me={{ fullName: me.data.fullName ?? "", phone: me.data.phone ?? "" }} />;
}

function Form({ on, off, vehicle, company, price, people, group, onChange, book, me }: Props & { me: Pick<Contact, "fullName" | "phone"> }) {
  const { t } = useTranslation();
  const money = useMoney();
  const go = useNavigate();
  const queries = useQueryClient();
  const [form, setForm] = useState({ ...me, people: String(people?.start ?? group ?? 1), women: "", men: "" });
  const [checked, setChecked] = useState(false);
  const phone = parseMobileNumber(form.phone);
  const count = Number(form.people);
  const wrongCount = people !== undefined && (!Number.isInteger(count) || count < 1 || count > people.most);
  const women = part(form.women);
  const men = part(form.men);
  const wrongGroup = Number.isNaN(women) || Number.isNaN(men) || (women ?? 0) + (men ?? 0) > count;
  const save = useMutation({
    mutationFn: book,
    onSuccess: async (id) => {
      void queries.invalidateQueries({ queryKey: ["bookings"] });
      void queries.invalidateQueries({ queryKey: ["hire-requests"] });
      if (id) await go(`/bookings/${id}/pay`, { replace: true });
    },
    onError: () => {
      onChange?.();
      void queries.invalidateQueries({ queryKey: ["offer"] });
      void queries.invalidateQueries({ queryKey: ["hire-requests"] });
    },
  });
  const change = (next: Partial<typeof form>) => {
    onChange?.();
    setForm({ ...form, ...next });
  };
  const submit = (event: SyntheticEvent) => {
    event.preventDefault();
    setChecked(true);
    if (form.fullName.trim() && phone && !wrongCount && !wrongGroup) save.mutate({ fullName: form.fullName.trim(), phone, people: count, women, men });
  };
  return (
    <form noValidate onSubmit={submit} className="mx-auto flex w-full max-w-2xl flex-col gap-5">
      <h1 className="text-2xl font-bold">{t("hireButton")}</h1>
      <Card className="flex flex-col gap-4">
        <RouteLine on={on} off={off} />
        <p className="font-semibold">
          {vehicle}, {company}
        </p>
        <Facts rows={[[t("payTotal"), price === undefined ? undefined : money(price)]]} />
      </Card>
      <Panel title={t("hireContact")}>
        {people && (
          <Field
            label={t("goPassengers")}
            type="number"
            inputMode="numeric"
            min={1}
            max={Math.min(people.most, MOST_PEOPLE)}
            value={form.people}
            onChange={(event) => change({ people: event.target.value })}
            error={checked && wrongCount ? t(count > people.most ? "errorVanSmall" : "errorPassengers") : undefined}
          />
        )}
        <Field label={t("hireWomen")} type="number" inputMode="numeric" min={0} value={form.women} onChange={(event) => change({ women: event.target.value })} />
        <Field
          label={t("hireMen")}
          type="number"
          inputMode="numeric"
          min={0}
          value={form.men}
          onChange={(event) => change({ men: event.target.value })}
          error={checked && !wrongCount && wrongGroup ? t("errorGroup") : undefined}
        />
        <Field label={t("fullName")} autoComplete="name" maxLength={100} value={form.fullName} onChange={(event) => change({ fullName: event.target.value })} error={checked && !form.fullName.trim() ? t("errorFullName") : undefined} />
        <Field label={t("phoneNumber")} type="tel" autoComplete="tel" value={form.phone} onChange={(event) => change({ phone: event.target.value })} error={checked && !phone ? t("errorPhone") : undefined} />
      </Panel>
      <p className="text-sm text-muted">{t("whoPrivacy")}</p>
      <Failure error={save.error} own={bookingErrors} />
      <Button type="submit" disabled={save.isPending || price === undefined}>
        {t("whoPay")}
      </Button>
    </form>
  );
}
