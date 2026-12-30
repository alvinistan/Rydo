import { Button, Panel } from "@marketplace/design-system";
import { momentAt } from "@marketplace/shared-types";
import { api, Failure, Field, type Place, PlaceField, useDates } from "@marketplace/web-core";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { type SyntheticEvent, useState } from "react";
import { useTranslation } from "react-i18next";
import { useNavigate, useSearchParams } from "react-router";
import { bookingErrors } from "../api";
import { readSearch } from "../search";
import { usePlace } from "../search-form";

const SOONEST = 3 * 60 * 60_000;

/** Tells the owners what is needed. They answer with a price. */
export function AskPage() {
  const { t, i18n } = useTranslation();
  const { today, timeZone } = useDates();
  const go = useNavigate();
  const queries = useQueryClient();
  const [params] = useSearchParams();
  const start = readSearch(params, today);
  const startFrom = usePlace(start.from);
  const startTo = usePlace(start.to);
  const [ownFrom, setFrom] = useState<Place>();
  const [ownTo, setTo] = useState<Place>();
  const [form, setForm] = useState({ day: start.date, time: "", people: String(start.people), bags: "0", category: "", ac: true, note: "" });
  const [checked, setChecked] = useState(false);
  const set = (part: Partial<typeof form>) => setForm({ ...form, ...part });
  const categories = useQuery({
    queryKey: ["categories"],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/vehicle-catalogue/categories", { signal })).data ?? [],
    staleTime: 60 * 60_000,
  });
  const from = ownFrom ?? startFrom;
  const to = ownTo ?? startTo;
  const [people, bags] = [Number(form.people), Number(form.bags)];
  const departs = form.day && form.time ? momentAt(form.day, form.time, timeZone) : undefined;
  const wrong = {
    places: !from || !to || from.id === to.id,
    time: !departs,
    people: !Number.isInteger(people) || people < 1 || people > 100,
    bags: form.bags === "" || !Number.isInteger(bags) || bags < 0 || bags > 100,
  };
  const ask = useMutation({
    mutationFn: async () => {
      if (!from || !to || !departs) return undefined;
      return (
        await api.POST("/api/v1/private-hires/requests", {
          body: {
            fromId: from.id,
            toId: to.id,
            departsAt: departs.toISOString(),
            passengers: people,
            largeBags: bags,
            airConditioned: form.ac,
            ...(form.category && { categoryId: form.category }),
            ...(form.note.trim() && { note: form.note.trim() }),
          },
        })
      ).data;
    },
    onSuccess: async (request) => {
      void queries.invalidateQueries({ queryKey: ["hire-requests"] });
      if (request) await go(`/hire/${request.id}`, { replace: true });
    },
  });
  const [tooSoon, setTooSoon] = useState(false);
  const submit = (event: SyntheticEvent) => {
    event.preventDefault();
    setChecked(true);
    const soon = departs !== undefined && departs.getTime() < Date.now() + SOONEST;
    setTooSoon(soon);
    if (!soon && !Object.values(wrong).some(Boolean)) ask.mutate();
  };
  const own = (item: { name: string; nameTa?: string; nameSi?: string }) => (i18n.language === "ta" ? item.nameTa : i18n.language === "si" ? item.nameSi : undefined) ?? item.name;
  return (
    <form noValidate onSubmit={submit} className="mx-auto flex w-full max-w-2xl flex-col gap-5">
      <h1 className="text-2xl font-bold">{t("hireAskTitle")}</h1>
      <Panel title={t("goHeading")}>
        <PlaceField label={t("goFrom")} value={from} onChange={setFrom} />
        <PlaceField label={t("goTo")} value={to} onChange={setTo} error={checked && wrong.places ? t("goPlaces") : undefined} />
        <div className="grid gap-4 sm:grid-cols-2">
          <Field label={t("goDate")} type="date" min={today} value={form.day} onChange={(event) => set({ day: event.target.value })} />
          <Field label={t("hireTime")} type="time" value={form.time} onChange={(event) => set({ time: event.target.value })} error={checked && (wrong.time || tooSoon) ? t("errorHireTime") : undefined} />
          <Field label={t("goPassengers")} type="number" inputMode="numeric" min={1} max={100} value={form.people} onChange={(event) => set({ people: event.target.value })} error={checked && wrong.people ? t("errorPassengers") : undefined} />
          <Field label={t("hireBags")} type="number" inputMode="numeric" min={0} max={100} value={form.bags} onChange={(event) => set({ bags: event.target.value })} error={checked && wrong.bags ? t("errorBags") : undefined} />
        </div>
      </Panel>
      <Panel title={t("hireVan")}>
        <Field label={t("hireSize")}>
          {(props) => (
            <select {...props} value={form.category} onChange={(event) => set({ category: event.target.value })}>
              <option value="">{t("hireAnySize")}</option>
              {categories.data?.map((category) => (
                <option key={category.id} value={category.id}>
                  {`${own(category)}, ${category.minPassengerSeats}–${category.maxPassengerSeats}`}
                </option>
              ))}
            </select>
          )}
        </Field>
        <label className="flex min-h-11 cursor-pointer items-center gap-3 font-semibold">
          <input type="checkbox" checked={form.ac} onChange={(event) => set({ ac: event.target.checked })} className="size-6 shrink-0 accent-blue" />
          {t("hireAc")}
        </label>
        <Field label={t("hireNote")}>{(props) => <textarea {...props} rows={3} maxLength={500} value={form.note} onChange={(event) => set({ note: event.target.value })} />}</Field>
      </Panel>
      <Failure error={ask.error} own={bookingErrors} />
      <Button type="submit" disabled={ask.isPending}>
        {t("hireSend")}
      </Button>
      <p className="text-center text-sm text-muted">{t("hireFree")}</p>
    </form>
  );
}
