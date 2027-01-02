import { Button, Card, cn, Facts } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { amount } from "@marketplace/shared-types";
import { api, Failure, Field, PlaceField, useChange, useDates, useMoney, useRoad, Waiting } from "@marketplace/web-core";
import { type ReactNode, useId, useState } from "react";
import { useTranslation } from "react-i18next";
import { useNavigate } from "react-router";
import { earnings, emptyRide, formOfPlan, formOfRide, type Journey, journeyOf, type Plan, type PlanInput, problems, type Ride, rideErrors, type RideForm, type StopRow, timesOf, whole, wishes, wishList } from "./rides";
import { useChoices } from "./use-rides";

const ways = [
  ["ONCE", "rideOnce", "rideOnceHelp"],
  ["RETURN", "rideReturn", "rideReturnHelp"],
  ["WEEKLY", "rideWeek", "rideWeekHelp"],
] as const satisfies readonly (readonly [RideForm["often"], MessageKey, MessageKey])[];

export function NewRidePage() {
  const { t } = useTranslation();
  return (
    <div className="flex max-w-3xl flex-col gap-5">
      <h1 className="text-2xl font-bold">{t("rideNew")}</h1>
      <RideEditor />
    </div>
  );
}

/** Writes a trip, or changes a draft or a weekly trip. Whatever stops it from going on sale is shown on its own page afterwards. */
export function RideEditor({ ride, plan, onDone }: { ride?: Ride; plan?: Plan; onDone?: () => void }) {
  const { t } = useTranslation();
  const dates = useDates();
  const navigate = useNavigate();
  const [form, setForm] = useState<RideForm>(() =>
    ride ? formOfRide(ride, dates.calendarDay(ride.departsAt), dates.timeZone) : plan ? formOfPlan(plan, dates.timeZone) : emptyRide,
  );
  const [checked, setChecked] = useState(false);
  const set = (change: Partial<RideForm>) => setForm((before) => ({ ...before, ...change }));

  const road = useRoad(form.from?.id, form.to?.id);
  const times = timesOf(form, road.data?.minutes, dates.timeZone);
  const choices = useChoices(times && { departsAt: times.departs.toISOString(), arrivesAt: times.arrives.toISOString() });
  const car = choices.data?.cars.find((one) => one.id === form.vehicleId);
  const mostSeats = car?.mostSeats ?? 60;
  const mostDetour = choices.data?.mostDetourKm ?? 1000;
  const weekly = form.often === "WEEKLY";
  const back = form.often === "RETURN" && form.backDay && form.backLeaves ? timesOf({ ...form, day: form.backDay, leaves: form.backLeaves, arrives: "" }, 1, dates.timeZone)?.departs : undefined;
  const journey = journeyOf(form, times, mostSeats, dates.timeZone);
  const complete = journey && journey.detourKm <= mostDetour && (!weekly || form.weekdays.length > 0) && (form.often !== "RETURN" || back);

  const saveTrips = useChange(async ({ body, publish }: { body: { journey: Journey; departsAt: string; returnsAt?: string }; publish: boolean }) => {
    const saved = ride
      ? [(await api.PUT("/api/v1/car-sharing/owner/trips/{id}", { params: { path: { id: ride.id } }, body })).data]
      : ((await api.POST("/api/v1/car-sharing/owner/trips", { body })).data ?? []);
    const ids = saved.flatMap((one) => (one ? [one.id] : []));
    if (publish) {
      for (const id of ids) {
        // A trip that cannot go on sale is still saved, and its page says why.
        await api.POST("/api/v1/car-sharing/owner/trips/{id}/publish", { params: { path: { id } } }).catch(() => undefined);
      }
    }
    return ids;
  });
  const savePlan = useChange(async (body: PlanInput) =>
    (plan ? await api.PUT("/api/v1/car-sharing/owner/plans/{id}", { params: { path: { id: plan.id } }, body }) : await api.POST("/api/v1/car-sharing/owner/plans", { body })).data?.id,
  );
  const busy = saveTrips.isPending || savePlan.isPending;

  const finish = async (publish: boolean) => {
    setChecked(true);
    if (!complete || !times) return;
    try {
      if (weekly) {
        const id = await savePlan.mutateAsync({ journey, weekdays: [...form.weekdays].sort(), leaves: form.leaves, startsOn: form.day, ...(form.until && { endsOn: form.until }) });
        if (!onDone && id) void navigate(`/share-your-car/weekly/${id}`);
      } else {
        const ids = await saveTrips.mutateAsync({ body: { journey, departsAt: times.departs.toISOString(), ...(back && { returnsAt: back.toISOString() }) }, publish });
        if (!onDone) void navigate(ids.length === 1 ? `/share-your-car/trips/${ids[0]}` : "/share-your-car/trips");
      }
      onDone?.();
    } catch {
      // The failure is shown next to the buttons.
    }
  };

  const missing = (value: unknown) => (checked && !value ? t("errorNeeded") : undefined);
  const number = (text: string, from: number, to: number) => (checked && whole(text, from, to) === undefined ? t("errorRideNumber", { from, to }) : undefined);
  const price = amount(form.price);
  const limits = choices.data;
  const priceError =
    checked && !price
      ? t("errorAmount")
      : price && limits?.lowestPrice !== undefined && price < limits.lowestPrice
        ? t("errorRideLow")
        : price && limits?.highestPrice !== undefined && price > limits.highestPrice
          ? t("errorRideHigh")
          : undefined;

  return (
    <div className="flex flex-col gap-5">
      <Section title={t("tripWhere")}>
        <div className="grid gap-4 sm:grid-cols-2">
          <PlaceField label={t("tripFrom")} value={form.from} onChange={(from) => set({ from, arrives: "" })} error={missing(form.from)} />
          <PlaceField
            label={t("tripTo")}
            value={form.to}
            onChange={(to) => set({ to, arrives: "" })}
            error={form.to && form.to.id === form.from?.id ? t("errorTripSamePlace") : missing(form.to)}
          />
        </div>
        {!ride && !plan && (
          <fieldset className="flex flex-col gap-2">
            <legend className="mb-2 text-sm font-semibold">{t("rideOften")}</legend>
            {ways.map(([way, name, help]) => (
              <Choice key={way} name="often" checked={form.often === way} onChange={() => set({ often: way })} title={t(name)} note={t(help)} />
            ))}
          </fieldset>
        )}
        {weekly && <Weekdays chosen={form.weekdays} checked={checked} onChange={(weekdays) => set({ weekdays })} />}
        <div className="grid gap-4 sm:grid-cols-3">
          <Field
            label={t(weekly ? "serviceFirstDay" : "tripDate")}
            type="date"
            min={plan ? undefined : dates.today}
            value={form.day}
            onChange={(e) => set({ day: e.target.value })}
            error={missing(form.day)}
          />
          {weekly && <Field label={t("serviceLastDay")} type="date" min={form.day} value={form.until} onChange={(e) => set({ until: e.target.value })} />}
          <Field label={t("tripLeaves")} type="time" value={form.leaves} onChange={(e) => set({ leaves: e.target.value })} error={missing(form.leaves)} />
          <Field label={t("tripArrives")} type="time" value={form.arrives} onChange={(e) => set({ arrives: e.target.value })} error={form.leaves && form.day ? missing(times) : undefined} />
        </div>
        {!form.arrives && road.data && times && (
          <p className="text-sm text-muted">{t("tripEstimate", { time: weekly ? dates.time(times.arrives) : dates.dayTime(times.arrives), distance: road.data.distanceKm })}</p>
        )}
        {form.often === "RETURN" && (
          <div className="grid gap-4 sm:grid-cols-2">
            <Field label={t("rideBackDay")} type="date" min={form.day || dates.today} value={form.backDay} onChange={(e) => set({ backDay: e.target.value })} error={missing(form.backDay)} />
            <Field label={t("rideBackLeaves")} type="time" value={form.backLeaves} onChange={(e) => set({ backLeaves: e.target.value })} error={missing(form.backLeaves)} />
          </div>
        )}
        <Stops stops={form.stops} checked={checked} onChange={(stops) => set({ stops })} />
      </Section>

      <Section title={t("rideCar")}>
        {!times ? (
          <p className="text-muted">{t("tripTimesFirst")}</p>
        ) : !choices.data ? (
          <Waiting part error={choices.error} retry={choices.refetch} own={rideErrors} />
        ) : choices.data.cars.length === 0 ? (
          <p className="text-muted">{t("ownVehicleNone")}</p>
        ) : (
          <fieldset className="flex flex-col gap-2">
            <legend className="sr-only">{t("rideCar")}</legend>
            {choices.data.cars.map((one) => (
              <Choice
                key={one.id}
                name="car"
                checked={form.vehicleId === one.id}
                onChange={() => set({ vehicleId: one.id, seats: String(Math.min(whole(form.seats, 1, 60) ?? one.mostSeats, one.mostSeats)) })}
                title={`${one.title}, ${one.registrationNumber}`}
                note={one.problem && !weekly ? t(problems[one.problem]) : t("rideUpTo", { count: one.mostSeats })}
                problem={Boolean(one.problem) && !weekly}
              />
            ))}
            {checked && !form.vehicleId && <Problem>{t("errorRideCarNone")}</Problem>}
          </fieldset>
        )}
        <div className="grid gap-4 sm:grid-cols-2">
          <Field label={t("rideSeats")} type="number" inputMode="numeric" min={1} max={mostSeats} value={form.seats} onChange={(e) => set({ seats: e.target.value })} error={number(form.seats, 1, mostSeats)} />
          <Field label={t("rideDetour")} type="number" inputMode="numeric" min={0} max={mostDetour} value={form.detour} onChange={(e) => set({ detour: e.target.value })} error={number(form.detour, 0, mostDetour)} />
          <Field label={t("rideBags")} type="number" inputMode="numeric" min={0} max={20} value={form.bags} onChange={(e) => set({ bags: e.target.value })} error={number(form.bags, 0, 20)} />
          <Field label={t("rideBagKg")} type="number" inputMode="numeric" min={1} max={100} value={form.bagKg} onChange={(e) => set({ bagKg: e.target.value })} error={form.bagKg ? number(form.bagKg, 1, 100) : undefined} />
        </div>
        <fieldset className="flex flex-col">
          <legend className="text-sm font-semibold">{t("rideWishes")}</legend>
          {wishList.map((wish) => (
            <Tick
              key={wish}
              label={t(wishes[wish])}
              on={form.wishes.includes(wish)}
              onChange={(on) => set({ wishes: on ? [...form.wishes, wish] : form.wishes.filter((other) => other !== wish) })}
            />
          ))}
        </fieldset>
      </Section>

      <Section title={t("ridePrice")}>
        <Field label={t("tripSeatPrice")} inputMode="decimal" value={form.price} onChange={(e) => set({ price: e.target.value })} disabled={ride?.priceFixed} error={priceError} />
        <p className="text-sm text-muted">{t(ride?.priceFixed ? "ridePriceFixed" : "ridePriceHelp")}</p>
        {plan && <p className="text-sm text-muted">{t("ridePricePlan")}</p>}
        {limits && price && <Money price={price} seats={whole(form.seats, 1, mostSeats)} percent={limits.commissionPercent} />}
      </Section>

      <Card className="flex flex-col gap-3 p-5">
        {weekly && plan && <p className="text-muted">{t("serviceChangeNote")}</p>}
        <Failure error={saveTrips.error ?? savePlan.error} own={rideErrors} />
        {checked && !complete && <Problem>{t("errorTripIncomplete")}</Problem>}
        <Button disabled={busy} onClick={() => void finish(true)}>
          {t(plan ? "serviceSave" : "tripPublish")}
        </Button>
        {!weekly && (
          <Button variant="outline" disabled={busy} onClick={() => void finish(false)}>
            {t("tripSave")}
          </Button>
        )}
        {onDone && (
          <Button variant="outline" disabled={busy} onClick={onDone}>
            {t("ownCancel")}
          </Button>
        )}
      </Card>
    </div>
  );
}

function Money({ price, seats, percent }: { price: number; seats: number | undefined; percent: number }) {
  const { t } = useTranslation();
  const money = useMoney();
  if (!seats) return null;
  const { sum, commission, rest } = earnings(price, seats, percent);
  return (
    <Facts
      rows={[
        [t("tripIfAll"), money(sum)],
        [t("tripCommission", { percent: String(percent) }), money(commission)],
        [t("tripYouGet"), money(rest)],
      ]}
    />
  );
}

function Weekdays({ chosen, checked, onChange }: { chosen: number[]; checked: boolean; onChange: (days: number[]) => void }) {
  const { t } = useTranslation();
  const { weekday } = useDates();
  const id = useId();
  const days = [1, 2, 3, 4, 5, 6, 7];
  return (
    <div role="group" aria-labelledby={id} className="flex flex-col gap-2">
      <span id={id} className="text-sm font-semibold">
        {t("rideWeekHelp")}
      </span>
      <div className="flex flex-wrap gap-2">
        {days.map((day) => {
          const on = chosen.includes(day);
          return (
            <button
              key={day}
              type="button"
              aria-pressed={on}
              onClick={() => onChange(on ? chosen.filter((other) => other !== day) : [...chosen, day])}
              className={cn("min-h-12 min-w-15 cursor-pointer rounded-xl border px-2 font-semibold", on ? "border-blue bg-blue text-white" : "border-line bg-surface")}
            >
              {weekday(day)}
            </button>
          );
        })}
      </div>
      <div className="flex flex-wrap gap-2">
        <Button variant="outline" onClick={() => onChange(days.slice(0, 5))}>
          {t("rideMonFri")}
        </Button>
        <Button variant="outline" onClick={() => onChange(days.slice(5))}>
          {t("rideSatSun")}
        </Button>
      </div>
      {checked && chosen.length === 0 && <Problem>{t("errorServiceDays")}</Problem>}
    </div>
  );
}

function Stops({ stops, checked, onChange }: { stops: StopRow[]; checked: boolean; onChange: (stops: StopRow[]) => void }) {
  const { t } = useTranslation();
  const change = (key: number, part: Partial<StopRow>) => onChange(stops.map((stop) => (stop.key === key ? { ...stop, ...part } : stop)));
  return (
    <fieldset className="flex flex-col gap-3">
      <legend className="mb-2 text-sm font-semibold">{t("rideStops")}</legend>
      {stops.map((stop, index) => {
        const label = t("rideStop", { number: index + 1 });
        return (
          <div key={stop.key} role="group" aria-label={label} className="flex flex-col gap-2 rounded-xl bg-canvas p-4">
            <div className="flex flex-wrap items-end gap-3">
              <div className="flex-[2_1_12rem]">
                <PlaceField label={t("tripPlace")} value={stop.place} onChange={(place) => change(stop.key, { place })} error={checked && !stop.place ? t("errorNeeded") : undefined} />
              </div>
              <div className="flex-[1_1_8rem]">
                <Field label={t("tripTime")} type="time" value={stop.time} onChange={(e) => change(stop.key, { time: e.target.value })} error={checked && !stop.time ? t("errorNeeded") : undefined} />
              </div>
              <Button variant="outline" aria-label={`${t("ownRemove")}: ${label}`} onClick={() => onChange(stops.filter((other) => other.key !== stop.key))}>
                {t("ownRemove")}
              </Button>
            </div>
            <div className="flex flex-wrap gap-x-5">
              <Tick label={t("rideStopOn")} on={stop.pickup} onChange={(pickup) => change(stop.key, { pickup })} />
              <Tick label={t("rideStopOff")} on={stop.dropoff} onChange={(dropoff) => change(stop.key, { dropoff })} />
            </div>
            {checked && !stop.pickup && !stop.dropoff && <Problem>{t("errorRideStops")}</Problem>}
          </div>
        );
      })}
      <Button
        variant="outline"
        className="self-start"
        disabled={stops.length >= 20}
        onClick={() => onChange([...stops, { key: Math.max(0, ...stops.map((stop) => stop.key)) + 1, place: undefined, time: "", pickup: true, dropoff: true }])}
      >
        {t("rideStopAdd")}
      </Button>
    </fieldset>
  );
}

function Section({ title, children }: { title: string; children: ReactNode }) {
  return (
    <Card className="flex flex-col gap-4 p-5">
      <h2 className="text-lg font-bold">{title}</h2>
      {children}
    </Card>
  );
}

function Problem({ children }: { children: ReactNode }) {
  return (
    <p role="alert" className="text-sm text-danger">
      {children}
    </p>
  );
}

export function Tick({ label, on, onChange }: { label: string; on: boolean; onChange: (on: boolean) => void }) {
  return (
    <label className="flex min-h-11 cursor-pointer items-center gap-3">
      <input type="checkbox" className="size-5 shrink-0" checked={on} onChange={(e) => onChange(e.target.checked)} />
      {label}
    </label>
  );
}

function Choice({ name, checked, onChange, title, note, problem }: { name: string; checked: boolean; onChange: () => void; title: string; note: string; problem?: boolean }) {
  return (
    <label className="flex min-h-14 cursor-pointer items-center gap-3 rounded-xl border border-line px-4 py-2.5 has-checked:border-blue has-checked:bg-blue/5">
      <input type="radio" name={name} className="size-5 shrink-0" checked={checked} onChange={onChange} />
      <span className="flex min-w-0 flex-col">
        <span className="font-semibold">{title}</span>
        <span className={problem ? "text-sm font-medium text-orange-text" : "text-sm text-muted"}>{note}</span>
      </span>
    </label>
  );
}
