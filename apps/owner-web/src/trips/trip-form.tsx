import { Button, Card, Facts } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { amount } from "@marketplace/shared-types";
import { api, Failure, Field, PlaceField, SeatPlan, type Trip, type TripInput, useChange, useCompany, useDates, useMoney, useRoad, useVansForTrip, type VanChoice, Waiting } from "@marketplace/web-core";
import { type ReactNode, useState } from "react";
import { useTranslation } from "react-i18next";
import { useNavigate } from "react-router";
import { NoCompany } from "../no-company";
import { StopsEditor } from "./stops-editor";
import { closedIn, driverProblems, earnings, emptyForm, formOf, inputOf, planOf, timesOf, tripErrors, type TripForm, vanProblems } from "./trips";

const modes = [
  ["FLEXIBLE", "tripBoth", "tripBothHelp"],
  ["SEAT_ONLY", "tripSeatsOnly", "tripSeatsOnlyHelp"],
  ["PRIVATE_ONLY", "tripFullVanOnly", "tripFullVanHelp"],
] as const satisfies readonly (readonly [Trip["mode"], MessageKey, MessageKey])[];

export function NewTripPage() {
  const { t } = useTranslation();
  const company = useCompany();
  if (company.data === null) return <NoCompany />;
  if (!company.data) return <Waiting error={company.error} retry={company.refetch} />;
  return (
    <div className="flex max-w-6xl flex-col gap-5">
      <h1 className="text-2xl font-bold">{t("tripNew")}</h1>
      <TripEditor />
    </div>
  );
}

/** Writes a new trip or changes a draft. The server checks everything again when the trip goes on sale. */
export function TripEditor({ trip, onDone }: { trip?: Trip; onDone?: () => void }) {
  const { t } = useTranslation();
  const dates = useDates();
  const navigate = useNavigate();
  const [form, setForm] = useState<TripForm>(() => (trip ? formOf(trip, dates.calendarDay(trip.departsAt), dates.timeZone) : emptyForm));
  const [checked, setChecked] = useState(false);
  // A trip that was saved but could not go on sale is changed the next time, not written twice.
  const [savedId, setSavedId] = useState(trip?.id);
  const set = (change: Partial<TripForm>) => setForm((before) => ({ ...before, ...change }));

  const road = useRoad(form.from?.id, form.to?.id);
  const times = timesOf(form, road.data?.minutes, dates.timeZone);
  const vans = useVansForTrip(times && { departsAt: times.departs.toISOString(), arrivesAt: times.arrives.toISOString() });
  const van = vans.data?.find((v) => v.id === form.vehicleId);
  const driverId = form.driverId || van?.drivers.find((d) => d.role && !d.problem)?.id || "";
  const driver = van?.drivers.find((d) => d.id === driverId);
  const plan = van && planOf(form, van);
  const closed = plan ? closedIn(plan) : [];
  const open = plan ? plan.length - closed.length : 0;
  const filled = inputOf(form, times, dates.timeZone);
  const input = filled && form.closed && plan ? { ...filled, closedSeats: closed } : filled;

  const save = useChange(async (body: TripInput) => {
    const { data } = savedId
      ? await api.PUT("/api/v1/trips/{id}", { params: { path: { id: savedId } }, body })
      : await api.POST("/api/v1/trips", { body });
    if (data) setSavedId(data.id);
    return data?.id;
  });
  const publish = useChange((ids: { id: string; driverId: string }) =>
    api.POST("/api/v1/trips/{id}/publish", { params: { path: { id: ids.id } }, body: { driverId: ids.driverId } }),
  );
  const busy = save.isPending || publish.isPending;
  const finish = async (sell: boolean) => {
    setChecked(true);
    publish.reset();
    if (!input || (plan && open === 0) || (sell && (!driver || driver.problem || van?.problem))) return;
    try {
      const id = await save.mutateAsync(input);
      if (!id) return;
      if (sell) await publish.mutateAsync({ id, driverId });
      if (onDone) onDone();
      else void navigate(`/trips/${id}`);
    } catch {
      // The failure is shown next to the buttons.
    }
  };
  const vanNote = (v: VanChoice) => {
    if (v.problem) return t(vanProblems[v.problem]);
    const usual = v.drivers.find((d) => d.role === "PRIMARY");
    if (!usual) return t("ownNoDriver");
    return usual.problem ? `${t("ownDriverIs", { name: usual.fullName })}: ${t(driverProblems[usual.problem])}` : t("tripDriverFree", { name: usual.fullName });
  };
  const missing = (value: unknown) => (checked && !value ? t("errorNeeded") : undefined);

  return (
    <div className="flex flex-wrap items-start gap-5">
      <div className="flex min-w-0 flex-[2_1_500px] flex-col gap-5">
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
          <div className="grid gap-4 sm:grid-cols-3">
            <Field label={t("tripDate")} type="date" min={dates.today} value={form.day} onChange={(e) => set({ day: e.target.value })} error={missing(form.day)} />
            <Field label={t("tripLeaves")} type="time" value={form.leaves} onChange={(e) => set({ leaves: e.target.value })} error={missing(form.leaves)} />
            <Field label={t("tripArrives")} type="time" value={form.arrives} onChange={(e) => set({ arrives: e.target.value })} error={form.leaves && form.day ? missing(times) : undefined} />
          </div>
          {!form.arrives && road.data && times && (
            <p className="text-sm text-muted">
              {t("tripEstimate", { time: dates.dayTime(times.arrives), distance: road.data.distanceKm })}
            </p>
          )}
          <StopsEditor form={form} arrives={times?.arrives} onChange={(stops) => set({ stops })} checked={checked} />
        </Section>

        <Section title={t("tripSell")}>
          <fieldset className="flex flex-col gap-2">
            <legend className="sr-only">{t("tripSell")}</legend>
            {modes.map(([mode, name, help]) => (
              <Choice key={mode} name="mode" checked={form.mode === mode} onChange={() => set({ mode })} title={t(name)} note={t(help)} />
            ))}
          </fieldset>
          <div className="grid gap-4 sm:grid-cols-2">
            {form.mode !== "PRIVATE_ONLY" && (
              <Field
                label={t("tripSeatPrice")}
                inputMode="decimal"
                value={form.seatPrice}
                onChange={(e) => set({ seatPrice: e.target.value })}
                error={checked && !amount(form.seatPrice) ? t("errorAmount") : undefined}
              />
            )}
            {form.mode !== "SEAT_ONLY" && (
              <Field
                label={t("tripVanPrice")}
                inputMode="decimal"
                value={form.vanPrice}
                onChange={(e) => set({ vanPrice: e.target.value })}
                error={checked && !amount(form.vanPrice) ? t("errorAmount") : undefined}
              />
            )}
          </div>
          {form.mode !== "PRIVATE_ONLY" && (
            <label className="flex min-h-11 items-center gap-3 font-semibold">
              <input type="checkbox" className="size-5 shrink-0" checked={form.transfers} onChange={(e) => set({ transfers: e.target.checked })} />
              {t("tripTransfers")}
            </label>
          )}
          <Field label={t("tripNote")}>
            {(props) => <textarea {...props} rows={2} maxLength={500} value={form.description} onChange={(e) => set({ description: e.target.value })} />}
          </Field>
        </Section>

        <Section title={t("tripWhichVan")}>
          {!times ? (
            <p className="text-muted">{t("tripTimesFirst")}</p>
          ) : !vans.data ? (
            <Waiting part error={vans.error} retry={vans.refetch} own={tripErrors} />
          ) : vans.data.length === 0 ? (
            <p className="text-muted">{t("ownVehicleNone")}</p>
          ) : (
            <fieldset className="flex flex-col gap-2">
              <legend className="sr-only">{t("tripWhichVan")}</legend>
              {vans.data.map((v) => (
                <Choice
                  key={v.id}
                  name="van"
                  checked={form.vehicleId === v.id}
                  onChange={() => set({ vehicleId: v.id, driverId: "", closed: undefined })}
                  title={t("tripVanSeats", { vehicle: `${v.registrationNumber}, ${v.title}`, count: v.seats })}
                  note={vanNote(v)}
                  problem={Boolean(v.problem)}
                />
              ))}
              {checked && !form.vehicleId && <Problem>{t("errorTripChooseVan")}</Problem>}
            </fieldset>
          )}
          {van && (
            <Field label={t("ownDriver")} error={checked && (!driver || driver.problem) ? t("errorTripDriver") : undefined}>
              {(props) => (
                <select {...props} value={driverId} onChange={(e) => set({ driverId: e.target.value })}>
                  <option value="">{t("ownChoose")}</option>
                  {van.drivers.map((d) => (
                    <option key={d.id} value={d.id} disabled={Boolean(d.problem)}>
                      {d.problem ? `${d.fullName}: ${t(driverProblems[d.problem])}` : d.fullName}
                    </option>
                  ))}
                </select>
              )}
            </Field>
          )}
        </Section>

        {plan && !van?.problem && (
          <Section title={t("openSeatsTitle")}>
            {van?.wholeOnly && form.mode !== "PRIVATE_ONLY" && <Problem>{t("errorNoSeats")}</Problem>}
            <p className="text-sm text-muted">{t("openSeatsHelp")}</p>
            <SeatPlan
              seats={plan}
              onPick={(seat) => set({ closed: closed.includes(seat.label) ? closed.filter((label) => label !== seat.label) : [...closed, seat.label] })}
            />
            <p aria-live="polite" className="text-center font-semibold">
              {t("layoutCounts", { open, closed: closed.length })}
            </p>
            {open === 0 && <Problem>{t("errorNoSeatsOpen")}</Problem>}
            {form.closed && (
              <Button variant="outline" className="self-center" onClick={() => set({ closed: undefined })}>
                {t("openSeatsAsVan")}
              </Button>
            )}
          </Section>
        )}
      </div>

      <div className="flex min-w-0 flex-[1_1_300px] flex-col gap-5">
        <Preview form={form} times={times} van={van} open={open} />
        <Money form={form} van={van} open={open} />
        <Card className="flex flex-col gap-3 p-5">
          <Failure error={save.error ?? publish.error} own={tripErrors} />
          {publish.error && <p className="text-muted">{t("tripSavedOnly")}</p>}
          {checked && !input && <Problem>{t("errorTripIncomplete")}</Problem>}
          <Button disabled={busy} onClick={() => void finish(true)}>
            {t("tripPublish")}
          </Button>
          <Button variant="outline" disabled={busy} onClick={() => void finish(false)}>
            {t("tripSave")}
          </Button>
          {onDone && (
            <Button variant="outline" disabled={busy} onClick={onDone}>
              {t("ownCancel")}
            </Button>
          )}
        </Card>
      </div>
    </div>
  );
}

function Preview({ form, times, van, open }: { form: TripForm; times: { departs: Date; arrives: Date } | undefined; van: VanChoice | undefined; open: number }) {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const money = useMoney();
  const seat = amount(form.seatPrice);
  const whole = amount(form.vanPrice);
  return (
    <Card className="flex flex-col gap-3 p-5">
      <h2 className="text-lg font-bold">{t("tripPreview")}</h2>
      <Facts
        rows={[
          [t("tripLeaves"), times && dayTime(times.departs)],
          [t("tripArrives"), times && dayTime(times.arrives)],
          [t("ownVan"), van?.title],
          [t("tripSeats"), van && t("layoutCounts", { open, closed: van.layout.length - open })],
          [t("tripSeat"), form.mode !== "PRIVATE_ONLY" && seat ? money(seat) : undefined],
          [t("tripFullVan"), form.mode !== "SEAT_ONLY" && whole ? money(whole) : undefined],
        ]}
      />
    </Card>
  );
}

function Money({ form, van, open }: { form: TripForm; van: VanChoice | undefined; open: number }) {
  const { t } = useTranslation();
  const money = useMoney();
  if (!van) return null;
  const { sum, commission, rest } = earnings(form, open, van.commissionPercent);
  if (!sum) return null;
  return (
    <Card className="p-5">
      <Facts
        rows={[
          [t(form.mode === "PRIVATE_ONLY" ? "tripIfVan" : "tripIfAll"), money(sum)],
          [t("tripCommission", { percent: String(van.commissionPercent) }), money(commission)],
          [t("tripYouGet"), money(rest)],
        ]}
      />
    </Card>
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
