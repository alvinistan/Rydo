import { Button, Card, cn, Panel, Pill } from "@marketplace/design-system";
import { api, Failure, Field, PlaceField, useDates, usePlaceName, Waiting } from "@marketplace/web-core";
import { useId, useState } from "react";
import { useTranslation } from "react-i18next";
import { Link } from "react-router";
import { type Service, type ServicePlan, useChange, useCompany, useRoad, useServices, useVehicles } from "../api";
import { NoCompany } from "../no-company";
import { dayProblems, firstTrip, formOfService, newService, planOf, serviceErrors, type ServiceForm, weekdayNumbers } from "./services";
import { StopsEditor } from "./stops-editor";
import { SeatsSold } from "./trip-table";
import { amount } from "./trips";

export function ServicesPage() {
  const { t } = useTranslation();
  const company = useCompany();
  const services = useServices(Boolean(company.data));
  const [adding, setAdding] = useState(false);
  if (company.data === null) return <NoCompany />;
  if (!services.data) return <Waiting error={company.error ?? services.error} retry={() => (company.data ? services.refetch() : company.refetch())} />;
  return (
    <div className="flex max-w-6xl flex-col gap-5">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <h1 className="text-2xl font-bold">{t("serviceTitle")}</h1>
        {!adding && <Button onClick={() => setAdding(true)}>{t("serviceAdd")}</Button>}
      </div>
      {adding && <NewService onDone={() => setAdding(false)} />}
      {services.data.length === 0 && !adding && <Card className="p-5 text-muted">{t("serviceNone")}</Card>}
      {services.data.map((service) => (
        <div key={service.id} className="flex flex-wrap items-start gap-5">
          <div className="min-w-0 flex-[2_1_460px]">
            <Running service={service} />
          </div>
          <div className="min-w-0 flex-[1_1_340px]">
            <NextDays service={service} />
          </div>
        </div>
      ))}
    </div>
  );
}

function NewService({ onDone }: { onDone: () => void }) {
  const { t } = useTranslation();
  const { today } = useDates();
  const [form, setForm] = useState(() => newService(today));
  const [checked, setChecked] = useState(false);
  const set = (change: Partial<ServiceForm>) => setForm((before) => ({ ...before, ...change }));
  const create = useChange((body: { fromId: string; toId: string; plan: ServicePlan }) => api.POST("/api/v1/scheduled-services", { body }));
  const { from, to } = form;
  const missing = (value: unknown) => (checked && !value ? t("errorNeeded") : undefined);
  return (
    <Panel title={t("serviceNew")}>
      <div className="grid gap-4 sm:grid-cols-2">
        <PlaceField label={t("tripFrom")} value={from} onChange={(place) => set({ from: place, arrives: "" })} error={missing(from)} />
        <PlaceField
          label={t("tripTo")}
          value={to}
          onChange={(place) => set({ to: place, arrives: "" })}
          error={to && to.id === from?.id ? t("errorTripSamePlace") : missing(to)}
        />
      </div>
      <PlanFields
        form={form}
        set={set}
        checked={checked}
        busy={create.isPending}
        error={create.error}
        submit={t("serviceStart")}
        onSubmit={(plan) => {
          setChecked(true);
          if (plan && from && to && from.id !== to.id) create.mutate({ fromId: from.id, toId: to.id, plan }, { onSuccess: onDone });
        }}
        onCancel={onDone}
      />
    </Panel>
  );
}

function Running({ service }: { service: Service }) {
  const { t } = useTranslation();
  const { timeZone } = useDates();
  const { name } = usePlaceName();
  const [form, setForm] = useState(() => formOfService(service, timeZone));
  const [checked, setChecked] = useState(false);
  const path = { params: { path: { id: service.id } } };
  const save = useChange((body: ServicePlan) => api.PUT("/api/v1/scheduled-services/{id}", { ...path, body }));
  const paused = service.status !== "ACTIVE";
  const turn = useChange(() => (paused ? api.POST("/api/v1/scheduled-services/{id}/resume", path) : api.POST("/api/v1/scheduled-services/{id}/pause", path)));
  return (
    <Panel
      title={t("serviceName", { from: name(service.from), to: name(service.to), time: service.leaves })}
      action={<Pill tone={paused ? "wait" : "good"}>{t(paused ? "tripPaused" : "serviceRunning")}</Pill>}
    >
      <PlanFields
        form={form}
        set={(change) => {
          save.reset();
          setForm((before) => ({ ...before, ...change }));
        }}
        checked={checked}
        busy={save.isPending || turn.isPending}
        error={save.error ?? turn.error}
        submit={t("serviceSave")}
        note={t("serviceChangeNote")}
        done={save.isSuccess ? t("serviceSaved") : undefined}
        onSubmit={(plan) => {
          setChecked(true);
          if (plan) save.mutate(plan);
        }}
        pause={{ label: t(paused ? "serviceResume" : "servicePause"), run: () => turn.mutate() }}
      />
    </Panel>
  );
}

interface PlanProps {
  form: ServiceForm;
  set: (change: Partial<ServiceForm>) => void;
  checked: boolean;
  busy: boolean;
  error: unknown;
  submit: string;
  onSubmit: (plan: ServicePlan | undefined) => void;
  note?: string;
  done?: string | undefined;
  onCancel?: () => void;
  pause?: { label: string; run: () => void };
}

function PlanFields({ form, set, checked, busy, error, submit, onSubmit, note, done, onCancel, pause }: PlanProps) {
  const { t } = useTranslation();
  const dates = useDates();
  const vehicles = useVehicles();
  const road = useRoad(form.from?.id, form.to?.id);
  const times = firstTrip(form, road.data?.minutes, dates.timeZone);
  const plan = planOf(form, times, dates.timeZone);
  const weekdaysId = useId();
  const missing = (value: unknown) => (checked && !value ? t("errorNeeded") : undefined);
  const count = form.weekdays.length;
  return (
    <>
      <div role="group" aria-labelledby={weekdaysId} className="flex flex-col gap-2">
        <span id={weekdaysId} className="text-sm font-semibold">
          {t("serviceRunsOn", { days: count === 7 ? t("serviceEveryDay") : t("serviceDaysAWeek", { count }) })}
        </span>
        <div className="flex flex-wrap gap-2">
          {weekdayNumbers.map((number) => {
            const on = form.weekdays.includes(number);
            return (
              <button
                key={number}
                type="button"
                aria-pressed={on}
                onClick={() => set({ weekdays: on ? form.weekdays.filter((d) => d !== number) : [...form.weekdays, number] })}
                className={cn("min-h-12 min-w-15 cursor-pointer rounded-xl border px-2 font-semibold", on ? "border-blue bg-blue text-white" : "border-line bg-surface")}
              >
                {dates.weekday(number)}
              </button>
            );
          })}
        </div>
        {checked && count === 0 && (
          <p role="alert" className="text-sm text-danger">
            {t("errorServiceDays")}
          </p>
        )}
      </div>
      <div className="grid gap-4 sm:grid-cols-2">
        <Field label={t("serviceFirstDay")} type="date" value={form.startsOn} onChange={(e) => set({ startsOn: e.target.value })} error={missing(form.startsOn)} />
        <Field label={t("serviceLastDay")} type="date" min={form.startsOn} value={form.endsOn} onChange={(e) => set({ endsOn: e.target.value })} />
        <Field label={t("tripLeaves")} type="time" value={form.leaves} onChange={(e) => set({ leaves: e.target.value })} error={missing(form.leaves)} />
        <Field label={t("tripArrives")} type="time" value={form.arrives} onChange={(e) => set({ arrives: e.target.value })} error={form.leaves && form.startsOn ? missing(times) : undefined} />
        <Field
          label={t("tripSeatPrice")}
          inputMode="decimal"
          value={form.seatPrice}
          onChange={(e) => set({ seatPrice: e.target.value })}
          error={checked && !amount(form.seatPrice) ? t("errorAmount") : undefined}
        />
        <Field label={t("serviceUsualVan")} error={checked && !form.vehicleId ? t("errorTripChooseVan") : undefined}>
          {(props) => (
            <select {...props} value={form.vehicleId} onChange={(e) => set({ vehicleId: e.target.value })}>
              <option value="">{t("ownChoose")}</option>
              {(vehicles.data ?? []).map((vehicle) => {
                const usual = vehicle.drivers.find((d) => d.role === "PRIMARY" && d.current);
                return (
                  <option key={vehicle.id} value={vehicle.id}>
                    {`${vehicle.registrationNumber}, ${usual ? t("ownDriverIs", { name: usual.name }) : t("ownNoDriver")}`}
                  </option>
                );
              })}
            </select>
          )}
        </Field>
      </div>
      {!form.arrives && road.data && times && (
        <p className="text-sm text-muted">{t("tripEstimate", { time: dates.time(times.arrives), distance: road.data.distanceKm })}</p>
      )}
      <StopsEditor form={form} arrives={times?.arrives} onChange={(stops) => set({ stops })} checked={checked} />
      <label className="flex min-h-11 items-center gap-3 font-semibold">
        <input type="checkbox" className="size-5 shrink-0" checked={form.transfers} onChange={(e) => set({ transfers: e.target.checked })} />
        {t("serviceTransfers")}
      </label>
      <p className="text-muted">{t("serviceDriverNote")}</p>
      {note && <p className="text-muted">{note}</p>}
      <Failure error={error} own={serviceErrors} />
      {checked && !plan && (
        <p role="alert" className="text-sm text-danger">
          {t("errorTripIncomplete")}
        </p>
      )}
      {done && <p role="status">{done}</p>}
      <div className="flex flex-wrap gap-3">
        <Button disabled={busy} onClick={() => onSubmit(plan)}>
          {submit}
        </Button>
        {pause && (
          <Button variant="outline" disabled={busy} onClick={pause.run}>
            {pause.label}
          </Button>
        )}
        {onCancel && (
          <Button variant="outline" disabled={busy} onClick={onCancel}>
            {t("ownCancel")}
          </Button>
        )}
      </div>
    </>
  );
}

const SHORT = 7;

function NextDays({ service }: { service: Service }) {
  const { t } = useTranslation();
  const { dayOfWeek } = useDates();
  const [all, setAll] = useState(false);
  const again = useChange(() => api.POST("/api/v1/scheduled-services/{id}/generate-trips", { params: { path: { id: service.id } } }));
  const days = all ? service.days : service.days.slice(0, SHORT);
  const cell = "border-b border-line px-4 py-2.5 text-left align-middle";
  return (
    <Panel title={t("serviceNextDays")} className="p-0">
      {days.length === 0 ? (
        <p className="p-5 text-muted">{t("serviceNoDays")}</p>
      ) : (
        <div className="relative overflow-x-auto">
          <table className="w-full border-collapse">
            <thead className="bg-canvas text-sm text-muted">
              <tr>
                {(["serviceDay", "tripSeatsSold", "serviceStatus"] as const).map((column) => (
                  <th key={column} scope="col" className={cn(cell, "font-semibold")}>
                    {t(column)}
                  </th>
                ))}
              </tr>
            </thead>
            <tbody>
              {days.map((day) => (
                <tr key={day.date}>
                  <td className={cell}>
                    {day.tripId ? (
                      <Link to={`/trips/${day.tripId}`} className="inline-flex min-h-11 items-center font-semibold text-blue-dark underline">
                        {dayOfWeek(day.date)}
                      </Link>
                    ) : (
                      dayOfWeek(day.date)
                    )}
                  </td>
                  <td className={cell}>{day.tripId && day.status !== "CANCELLED" && <SeatsSold trip={day} />}</td>
                  <td className={cell}>
                    <DayState day={day} />
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
      {(service.days.length > SHORT || service.days.some((day) => !day.tripId)) && (
        <div className="flex flex-wrap gap-3 p-4">
          {service.days.length > SHORT && (
            <Button variant="outline" aria-expanded={all} onClick={() => setAll(!all)}>
              {t(all ? "serviceFewerDays" : "serviceAllDays", { count: service.days.length })}
            </Button>
          )}
          {service.days.some((day) => !day.tripId) && (
            <Button variant="outline" disabled={again.isPending} onClick={() => again.mutate()}>
              {t("serviceTryAgain")}
            </Button>
          )}
          <Failure error={again.error} own={serviceErrors} />
        </div>
      )}
    </Panel>
  );
}

function DayState({ day }: { day: Service["days"][number] }) {
  const { t } = useTranslation();
  if (!day.tripId) return <span className="text-sm font-medium text-orange-text">{t(day.problem ? dayProblems[day.problem] : "tripNotOnSale")}</span>;
  if (day.status === "CANCELLED") return <Pill tone="bad">{t("tripCancelled")}</Pill>;
  if (day.status !== "PUBLISHED" && day.status !== "IN_PROGRESS") return <Pill tone="wait">{t("tripNotOnSale")}</Pill>;
  return (
    <span className="flex flex-col items-start gap-1">
      <Pill tone={day.seatsBooked === day.seats ? "good" : "plain"}>{t(day.seatsBooked === day.seats ? "tripSoldOut" : "serviceOpen")}</Pill>
      {!day.asPlanned && <span className="text-sm text-muted">{t("serviceAsBefore")}</span>}
    </span>
  );
}
