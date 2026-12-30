import { Button } from "@marketplace/design-system";
import { api, Field, type Place, PlaceField, useDates } from "@marketplace/web-core";
import { useQuery } from "@tanstack/react-query";
import { type SyntheticEvent, useState } from "react";
import { useTranslation } from "react-i18next";
import { useNavigate } from "react-router";
import { MOST_PEOPLE, type Search, writeSearch } from "./search";

/** A place from its id, for example after a reload. */
export function usePlace(id: string) {
  return useQuery({
    queryKey: ["place", id],
    queryFn: async ({ signal }): Promise<Place | undefined> => (await api.GET("/api/v1/places/{id}", { params: { path: { id } }, signal })).data,
    enabled: id !== "",
    staleTime: Infinity,
    retry: false,
  }).data;
}

const buttons = { "/trips": "goFind", "/full-van": "hireFind", "/cars": "rideFind" } as const;

/** Looks for van seats, full vans or shared cars. Each service has its own results on its own page. */
export function SearchForm({ start, page = "/trips" }: { start?: Search; page?: keyof typeof buttons }) {
  const { t } = useTranslation();
  const { today } = useDates();
  const go = useNavigate();
  const startFrom = usePlace(start?.from ?? "");
  const startTo = usePlace(start?.to ?? "");
  const [ownFrom, setFrom] = useState<Place>();
  const [ownTo, setTo] = useState<Place>();
  const [date, setDate] = useState(start?.date);
  const [people, setPeople] = useState(String(start?.people ?? 1));
  const [checked, setChecked] = useState(false);
  const from = ownFrom ?? startFrom;
  const to = ownTo ?? startTo;
  const day = date ?? today;
  const count = Number(people);
  const wrongPlaces = !from || !to || from.id === to.id;
  const wrongCount = !Number.isInteger(count) || count < 1 || count > MOST_PEOPLE;

  const submit = (event: SyntheticEvent) => {
    event.preventDefault();
    setChecked(true);
    if (!from || !to || wrongPlaces || wrongCount || day < today) return;
    void go(`${page}?${writeSearch({ from: from.id, to: to.id, date: day, people: count })}`);
  };

  return (
    <form noValidate onSubmit={submit} className="flex flex-wrap items-end gap-3 rounded-2xl border border-line bg-surface p-4 text-navy">
      <div className="flex-[1_1_11rem]">
        <PlaceField label={t("goFrom")} value={from} onChange={setFrom} />
      </div>
      <div className="flex-[1_1_11rem]">
        <PlaceField label={t("goTo")} value={to} onChange={setTo} />
      </div>
      <div className="flex-[1_1_9rem]">
        <Field label={t("goDate")} type="date" min={today} value={day} onChange={(event) => setDate(event.target.value)} error={checked && day < today ? t("errorEndDate") : undefined} />
      </div>
      <div className="flex-[1_1_7rem]">
        <Field
          label={t("goPassengers")}
          type="number"
          inputMode="numeric"
          min={1}
          max={MOST_PEOPLE}
          value={people}
          onChange={(event) => setPeople(event.target.value)}
          error={checked && wrongCount ? t("errorPassengers") : undefined}
        />
      </div>
      <Button type="submit" className="flex-[1_1_9rem]">
        {t(buttons[page])}
      </Button>
      {checked && wrongPlaces && (
        <p role="alert" className="w-full text-sm text-danger">
          {t("goPlaces")}
        </p>
      )}
    </form>
  );
}
