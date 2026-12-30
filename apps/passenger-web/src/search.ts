import type { Offer } from "./api";

/** What the passenger looks for. It stays in the address of the page, so that a link or a reload finds the same. */
export interface Search {
  from: string;
  to: string;
  date: string;
  people: number;
}

export const MOST_PEOPLE = 20;

export function readSearch(params: URLSearchParams, today: string): Search {
  const date = params.get("date") ?? "";
  const people = Number(params.get("people"));
  return {
    from: params.get("from") ?? "",
    to: params.get("to") ?? "",
    date: /^\d{4}-\d{2}-\d{2}$/.test(date) && date >= today ? date : today,
    people: Number.isInteger(people) && people >= 1 && people <= MOST_PEOPLE ? people : 1,
  };
}

export const writeSearch = ({ from, to, date, people }: Search) => new URLSearchParams({ from, to, date, people: String(people) }).toString();

export interface Filters {
  ac: boolean[];
  categories: string[];
  features: string[];
  highRoof: boolean;
  products: Offer["product"][];
}

export const noFilters: Filters = { ac: [], categories: [], features: [], highRoof: false, products: [] };

/** Within one group any choice is enough. Every comfort that was chosen must be there. */
export function fits(offer: Offer, filters: Filters) {
  return (
    (filters.ac.length === 0 || filters.ac.includes(offer.airConditioned)) &&
    (filters.categories.length === 0 || filters.categories.includes(offer.categoryId)) &&
    (filters.products.length === 0 || filters.products.includes(offer.product)) &&
    (!filters.highRoof || isHighRoof(offer)) &&
    filters.features.every((feature) => offer.features.includes(feature))
  );
}

export const isHighRoof = (offer: Offer) => /high/i.test(offer.roofType ?? "");

export const toggle = <T>(list: T[], item: T) => (list.includes(item) ? list.filter((other) => other !== item) : [...list, item]);

/** Adds or removes a seat. With all seats chosen, a new one takes the place of the oldest. */
export function pick(chosen: number[], seat: number, people: number) {
  return chosen.includes(seat) ? chosen.filter((other) => other !== seat) : [...chosen, seat].slice(-people);
}
