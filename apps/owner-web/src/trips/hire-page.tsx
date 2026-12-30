import { Button, Card, cn, Facts, Panel, Pill, type PillTone } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import type { components } from "@marketplace/api-client";
import { amount } from "@marketplace/shared-types";
import { api, Failure, Field, useChange, useCompany, useDates, useMoney, usePlaceName, Waiting } from "@marketplace/web-core";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import { type SyntheticEvent, useState } from "react";
import { useTranslation } from "react-i18next";
import { NoCompany } from "../no-company";
import { shares, tripErrors } from "./trips";

type Lead = components["schemas"]["HireRequest"];
type Quote = components["schemas"]["HireQuote"];

const LEADS = ["hire-leads"];

const hireErrors = {
  ...tripErrors,
  VAN_NOT_FREE: "leadNoVan",
  REQUEST_ENDED: "errorHireEnded",
  HIRE_NOT_FOUND: "errorHireEnded",
  REQUEST_BEING_PAID: "errorHireEnded",
  ALREADY_ANSWERED: "errorLeadAnswered",
  QUOTE_GONE: "errorHireEnded",
  QUOTE_TAKEN: "errorLeadTaken",
} as const satisfies Record<string, MessageKey>;

/** What happened to the price of this company. */
function stateOf(lead: Lead, quote: Quote): { pill: MessageKey; tone: PillTone; text: MessageKey } {
  if (quote.status === "ACCEPTED") {
    return lead.status === "ACCEPTED" ? { pill: "leadPillWon", tone: "good", text: "leadWon" } : { pill: "leadPillPaying", tone: "wait", text: "leadPaying" };
  }
  if (quote.status === "OFFERED") return { pill: "leadPillSent", tone: "plain", text: "leadSent" };
  return { pill: "leadPillLost", tone: "plain", text: "leadLost" };
}

/** Passengers ask for a whole van here, and the company answers with a price. */
export function HirePage() {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const { name } = usePlaceName();
  const company = useCompany();
  const [chosen, setChosen] = useState<string>();
  const leads = useQuery({
    queryKey: LEADS,
    queryFn: async ({ signal }) => (await api.GET("/api/v1/private-hires/leads", { signal })).data ?? [],
    enabled: Boolean(company.data),
    refetchInterval: 30_000,
    retry: false,
  });
  if (company.data === null) return <NoCompany />;
  if (!leads.data) return <Waiting error={company.error ?? leads.error} retry={() => (company.data ? leads.refetch() : company.refetch())} own={hireErrors} />;
  const lead = leads.data.find((one) => one.id === chosen) ?? leads.data[0];
  return (
    <div className="flex max-w-6xl flex-col gap-5">
      <h1 className="text-2xl font-bold">{t("leadTitle")}</h1>
      <div className="flex flex-wrap items-start gap-5">
        <Panel title={t("leadRequests")} className="min-w-0 flex-[1_1_280px] p-0">
          {leads.data.length === 0 ? (
            <p className="p-5 text-muted">{t("leadNone")}</p>
          ) : (
            <ul>
              {leads.data.map((one) => {
                const state = one.quotes[0] && stateOf(one, one.quotes[0]);
                return (
                  <li key={one.id}>
                    <button
                      type="button"
                      aria-pressed={one === lead}
                      onClick={() => setChosen(one.id)}
                      className={cn("flex w-full cursor-pointer flex-col items-start gap-1 border-b border-line px-4 py-3 text-left", one === lead && "bg-blue/10")}
                    >
                      <span className="font-semibold">{`${name(one.from)} → ${name(one.to)}`}</span>
                      <span className="text-sm text-muted">{`${dayTime(one.departsAt)}, ${t("hirePeople", { count: one.passengers })}`}</span>
                      {state && <Pill tone={state.tone}>{t(state.pill)}</Pill>}
                    </button>
                  </li>
                );
              })}
            </ul>
          )}
        </Panel>
        {lead && <Details key={lead.id} lead={lead} />}
      </div>
    </div>
  );
}

function Details({ lead }: { lead: Lead }) {
  const { t, i18n } = useTranslation();
  const { dayTime } = useDates();
  const { name } = usePlaceName();
  const categories = useQuery({
    queryKey: ["categories"],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/vehicle-catalogue/categories", { signal })).data ?? [],
    staleTime: 60 * 60_000,
  });
  const size = categories.data?.find((category) => category.id === lead.categoryId);
  const sizeName = size && ((i18n.language === "ta" ? size.nameTa : i18n.language === "si" ? size.nameSi : undefined) ?? size.name);
  const quote = lead.quotes[0];
  return (
    <div className="flex min-w-0 flex-[2_1_460px] flex-col gap-5">
      <Panel title={t("findTitle", { from: name(lead.from), to: name(lead.to) })} action={!quote && <Pill tone="wait">{t("leadAnswerBy", { time: dayTime(lead.answersUntil) })}</Pill>}>
        <Facts
          rows={[
            [t("leadWhen"), dayTime(lead.departsAt)],
            [t("goPassengers"), `${t("hirePeople", { count: lead.passengers })}, ${t("leadBags", { count: lead.largeBags })}`],
            [t("leadWants"), [...(lead.airConditioned ? [t("findAc")] : []), sizeName ?? t("hireAnySize")].join(", ")],
            [t("leadDistance"), t("leadKm", { count: lead.distanceKm })],
          ]}
        />
        {lead.note && <p className="wrap-anywhere text-muted">{lead.note}</p>}
      </Panel>
      {quote ? <Sent lead={lead} quote={quote} /> : <PriceForm lead={lead} />}
    </div>
  );
}

function Sent({ lead, quote }: { lead: Lead; quote: Quote }) {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const money = useMoney();
  const queries = useQueryClient();
  const state = stateOf(lead, quote);
  const withdraw = useChange(async () => {
    try {
      return await api.POST("/api/v1/private-hires/quotes/{id}/withdraw", { params: { path: { id: quote.id } } });
    } finally {
      await queries.invalidateQueries({ queryKey: LEADS });
    }
  });
  return (
    <Panel title={t("leadYourPrice")} action={<Pill tone={state.tone}>{t(state.pill)}</Pill>}>
      <p role="status">{t(state.text, { time: dayTime(lead.pricesUntil) })}</p>
      <Facts
        rows={[
          [t("ownVan"), quote.vehicle],
          [t("tripFullVan"), money(quote.price)],
        ]}
      />
      <Failure error={withdraw.error} own={hireErrors} />
      {quote.status === "OFFERED" && (
        <Button variant="outline" className="self-start" disabled={withdraw.isPending} onClick={() => withdraw.mutate()}>
          {t("leadWithdraw")}
        </Button>
      )}
    </Panel>
  );
}

function PriceForm({ lead }: { lead: Lead }) {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const { name } = usePlaceName();
  const money = useMoney();
  const queries = useQueryClient();
  const [form, setForm] = useState({ vehicleId: "", driverId: "", price: "", waiting: "0", extraHour: "", fuel: true, tolls: true, parking: false });
  const [checked, setChecked] = useState(false);
  const set = (part: Partial<typeof form>) => setForm({ ...form, ...part });
  const path = { params: { path: { id: lead.id } } };
  const vans = useQuery({
    queryKey: [...LEADS, lead.id, "vans"],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/private-hires/leads/{id}/vans", { ...path, signal })).data ?? [],
    retry: false,
  });
  const refresh = () => queries.invalidateQueries({ queryKey: LEADS });
  const send = useChange(async (body: components["schemas"]["HireQuoteInput"]) => {
    try {
      return await api.POST("/api/v1/private-hires/quotes", { body });
    } finally {
      await refresh();
    }
  });
  const dismiss = useChange(async () => {
    try {
      return await api.POST("/api/v1/private-hires/leads/{id}/dismiss", path);
    } finally {
      await refresh();
    }
  });
  const busy = send.isPending || dismiss.isPending;
  const van = vans.data?.find((one) => one.id === form.vehicleId) ?? vans.data?.[0];
  const driver = van?.drivers.find((one) => one.id === form.driverId) ?? van?.drivers[0];
  const price = amount(form.price);
  const extraHour = amount(form.extraHour);
  const waiting = Number(form.waiting);
  const wrongWaiting = form.waiting === "" || !Number.isInteger(waiting) || waiting < 0 || waiting > 12;
  const wrongExtra = form.extraHour.trim() !== "" && !extraHour;
  const split = van && price ? shares(price, van.commissionPercent) : undefined;
  const submit = (event: SyntheticEvent) => {
    event.preventDefault();
    setChecked(true);
    if (!van || !driver || !price || wrongWaiting || wrongExtra) return;
    send.mutate({
      requestId: lead.id,
      vehicleId: van.id,
      driverId: driver.id,
      price,
      fuelIncluded: form.fuel,
      tollsIncluded: form.tolls,
      parkingIncluded: form.parking,
      waitingHoursIncluded: waiting,
      ...(extraHour && { extraHourPrice: extraHour }),
    });
  };
  const no = (
    <Button variant="outline" disabled={busy} onClick={() => dismiss.mutate()}>
      {t("leadDismiss")}
    </Button>
  );
  if (!vans.data) return <Waiting part error={vans.error} retry={vans.refetch} own={hireErrors} />;
  if (!van) {
    return (
      <Panel title={t("leadYourPrice")}>
        <p>{t("leadNoVan")}</p>
        <Failure error={dismiss.error} own={hireErrors} />
        <div className="flex">{no}</div>
      </Panel>
    );
  }
  return (
    <form noValidate onSubmit={submit}>
      <Card className="flex flex-col gap-4 p-5">
        <h2 className="text-lg font-bold">{t("leadYourPrice")}</h2>
        <div className="grid gap-4 sm:grid-cols-2">
          <Field label={t("ownVan")}>
            {(props) => (
              <select {...props} value={van.id} onChange={(event) => set({ vehicleId: event.target.value, driverId: "" })}>
                {vans.data.map((one) => (
                  <option key={one.id} value={one.id}>
                    {t("tripVanSeats", { vehicle: `${one.registrationNumber}, ${one.title}`, count: one.seats })}
                  </option>
                ))}
              </select>
            )}
          </Field>
          <Field label={t("ownDriver")}>
            {(props) => (
              <select {...props} value={driver?.id ?? ""} onChange={(event) => set({ driverId: event.target.value })}>
                {van.drivers.map((one) => (
                  <option key={one.id} value={one.id}>
                    {one.fullName}
                  </option>
                ))}
              </select>
            )}
          </Field>
          <Field label={t("leadPrice")} inputMode="decimal" value={form.price} onChange={(event) => set({ price: event.target.value })} error={checked && !price ? t("errorAmount") : undefined} />
          <Field label={t("leadWaiting")} type="number" inputMode="numeric" min={0} max={12} value={form.waiting} onChange={(event) => set({ waiting: event.target.value })} error={checked && wrongWaiting ? t("errorLeadWaiting") : undefined} />
          <Field label={t("leadExtraHour")} inputMode="decimal" value={form.extraHour} onChange={(event) => set({ extraHour: event.target.value })} error={checked && wrongExtra ? t("errorAmount") : undefined} />
        </div>
        {van.givesWay.length > 0 && (
          <div className="flex flex-col gap-1 rounded-xl bg-orange/10 p-4 text-orange-text">
            {van.givesWay.map((trip) => (
              <strong key={trip.departsAt}>{t("leadGivesWay", { trip: `${name(trip.from)} → ${name(trip.to)}`, time: dayTime(trip.departsAt) })}</strong>
            ))}
            <span>{t("leadGivesWayHelp")}</span>
          </div>
        )}
        <div className="flex flex-wrap gap-x-5">
          {(
            [
              ["fuel", "leadFuel"],
              ["tolls", "leadTolls"],
              ["parking", "leadParking"],
            ] as const
          ).map(([key, label]) => (
            <label key={key} className="flex min-h-11 cursor-pointer items-center gap-2 font-semibold">
              <input type="checkbox" className="size-5 shrink-0 accent-blue" checked={form[key]} onChange={(event) => set({ [key]: event.target.checked })} />
              {t(label)}
            </label>
          ))}
        </div>
        {split && (
          <Facts
            rows={[
              [t("tripCommission", { percent: String(van.commissionPercent) }), money(split.commission)],
              [t("tripYouGet"), money(split.rest)],
            ]}
          />
        )}
        <Failure error={send.error ?? dismiss.error} own={hireErrors} />
        <div className="flex flex-wrap gap-3">
          <Button type="submit" disabled={busy}>
            {t("leadSend")}
          </Button>
          {no}
        </div>
      </Card>
    </form>
  );
}
