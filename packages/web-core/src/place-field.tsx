import type { components } from "@marketplace/api-client";
import { cn } from "@marketplace/design-system";
import { useQuery } from "@tanstack/react-query";
import { useDeferredValue, useId, useState } from "react";
import { useTranslation } from "react-i18next";
import { Field } from "./field";
import { api } from "./session";

/** What a page needs to know of a chosen place. Stops of a company have no other names. */
export type Place = components["schemas"]["PlaceName"] & { areaEn?: string; areaTa?: string; areaSi?: string };

/** The name in the language of the reader. */
export function usePlaceName() {
  const { i18n } = useTranslation();
  const own = (en: string, ta?: string, si?: string) => (i18n.language === "ta" ? ta : i18n.language === "si" ? si : undefined) ?? en;
  return {
    name: (place: Place) => own(place.nameEn, place.nameTa, place.nameSi),
    area: (place: Place) => (place.areaEn ? own(place.areaEn, place.areaTa, place.areaSi) : undefined),
  };
}

interface PlaceFieldProps {
  label: string;
  value: Place | undefined;
  onChange: (place: Place | undefined) => void;
  /** Places that the search does not know, such as the stops of a company. */
  own?: Place[];
  error?: string | undefined;
}

/** Type a few letters in any language and choose a place from the list. */
export function PlaceField({ label, value, onChange, own = [], error }: PlaceFieldProps) {
  const { t } = useTranslation();
  const { name, area } = usePlaceName();
  const list = useId();
  const [words, setWords] = useState<string>();
  const [marked, setMarked] = useState(0);
  const asked = useDeferredValue(words?.trim() ?? "");
  const open = words !== undefined;
  const search = useQuery({
    queryKey: ["places", asked],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/places", { params: { query: { q: asked.slice(0, 60) } }, signal })).data ?? [],
    enabled: open,
    staleTime: 5 * 60_000,
    placeholderData: (before) => before,
  });
  const mine = own.filter((place) => place.nameEn.toLowerCase().includes(asked.toLowerCase()));
  const found: Place[] = [...mine, ...(search.data ?? [])];
  const choose = (place: Place) => {
    onChange(place);
    setWords(undefined);
  };
  const current = found[Math.min(marked, found.length - 1)];
  return (
    <div className="relative">
      <Field
        label={label}
        error={error}
        role="combobox"
        autoComplete="off"
        aria-expanded={open}
        aria-controls={list}
        aria-autocomplete="list"
        aria-activedescendant={open && current ? `${list}-${current.id}` : undefined}
        placeholder={t("placeFind")}
        value={words ?? (value ? name(value) : "")}
        onFocus={(event) => event.target.select()}
        onClick={() => setWords((before) => before ?? "")}
        onChange={(event) => {
          setWords(event.target.value);
          setMarked(0);
        }}
        // Leaving without a choice keeps the earlier place.
        onBlur={() => setWords(undefined)}
        onKeyDown={(event) => {
          if (event.key === "ArrowDown" || event.key === "ArrowUp") {
            event.preventDefault();
            if (!open) setWords("");
            else setMarked((n) => Math.max(0, Math.min(found.length - 1, n + (event.key === "ArrowDown" ? 1 : -1))));
          } else if (event.key === "Enter" && open) {
            event.preventDefault();
            if (current) choose(current);
          } else if (event.key === "Escape") {
            setWords(undefined);
          }
        }}
      />
      {open && (
        <ul id={list} role="listbox" aria-label={label} className="absolute z-10 mt-1 max-h-72 w-full overflow-y-auto rounded-xl border border-line bg-surface py-1 shadow-lg">
          {found.map((place) => (
            <li
              key={place.id}
              id={`${list}-${place.id}`}
              role="option"
              aria-selected={place === current}
              className={cn("flex min-h-11 cursor-pointer flex-col justify-center px-3.5 py-1.5 hover:bg-canvas", place === current && "bg-canvas")}
              // Before the input loses the focus and closes the list.
              onMouseDown={(event) => {
                event.preventDefault();
                choose(place);
              }}
            >
              <span className="font-semibold">{name(place)}</span>
              {area(place) && <span className="text-sm text-muted">{area(place)}</span>}
            </li>
          ))}
          {found.length === 0 && <li className="px-3.5 py-2 text-muted">{t(search.isError ? "errorConnection" : search.isFetching ? "loading" : "placeNoneFound")}</li>}
        </ul>
      )}
    </div>
  );
}
