import type { Page } from "@playwright/test";
import { checkAccessibility } from "./accessible";
import { query } from "./people";
import { readyCompany } from "./ready-company";

export const day = (days: number) => new Intl.DateTimeFormat("en-CA", { timeZone: "Asia/Colombo" }).format(Date.now() + days * 86_400_000);
export const shot = async (page: Page, name: string) => {
  await checkAccessibility(page);
  if (process.env.SHOTS) await page.screenshot({ path: `${process.env.SHOTS}/${name}.png`, fullPage: true });
};

export async function choose(page: Page, label: string, words: string, name: string) {
  await page.getByRole("combobox", { name: label, exact: true }).click();
  await page.getByRole("combobox", { name: label, exact: true }).fill(words);
  await page.getByRole("option", { name }).first().click();
}

/** A trip on sale. Selling itself has its own test. */
export function tripOnSale(phone: string, date: string) {
  query(`INSERT INTO users (full_name, phone, locale) VALUES ('Trip Owner', '${phone}', 'en') ON CONFLICT DO NOTHING`);
  const names = readyCompany(phone);
  return { id: putOnSale(phone, date), ...names };
}

/** One more trip of a company that is ready. The number keeps its reference apart. */
export function putOnSale(phone: string, date: string, number = "") {
  const id = query(`
    WITH company AS (SELECT o.id, o.user_id FROM owners o JOIN users u ON u.id = o.user_id WHERE u.phone = '${phone}'),
    van AS (SELECT v.id, l.id AS layout FROM vehicles v JOIN company c ON c.id = v.owner_id JOIN vehicle_seat_layouts l ON l.vehicle_id = v.id),
    ends AS (SELECT (SELECT id FROM locations WHERE name_en = 'Colombo' AND geo IS NOT NULL) AS a, (SELECT id FROM locations WHERE name_en = 'Jaffna' AND geo IS NOT NULL) AS b,
             ('${date} 09:00'::timestamp AT TIME ZONE 'Asia/Colombo') AS leaves)
    INSERT INTO trips (reference, owner_id, product_type, vehicle_id, origin_id, destination_id, departs_at, arrives_at, occupied, declared_mode,
        passenger_seats, layout_id, seat_price, whole_vehicle_price, status, created_by)
      SELECT 'TR-E2E${phone.slice(-6)}${number}', c.id, 'RETURN_TRIP', van.id, a, b, leaves, leaves + interval '8 hours',
        tstzrange(leaves, leaves + interval '9 hours'), 'FLEXIBLE', 9, van.layout, 4800, 38000, 'DRAFT', c.user_id
      FROM company c, van, ends RETURNING id`);
  query(`
    INSERT INTO trip_stops (trip_id, stop_no, location_id, allows_pickup, allows_dropoff, planned_at)
      SELECT id, 1, origin_id, true, false, departs_at FROM trips WHERE id = '${id}' UNION ALL
      SELECT id, 2, destination_id, false, true, arrives_at FROM trips WHERE id = '${id}';
    INSERT INTO trip_seats (trip_id, seat_no, passenger_seats, label, ladies_designated) SELECT '${id}', n, 9, n::text, n = 1 FROM generate_series(1, 9) n;
    INSERT INTO trip_assignments (trip_id, owner_id, driver_id, occupied, assigned_by)
      SELECT t.id, t.owner_id, d.id, t.occupied, t.created_by FROM trips t JOIN drivers d ON d.owner_id = t.owner_id WHERE t.id = '${id}';
    UPDATE trips SET status = 'PUBLISHED' WHERE id = '${id}'`);
  return id;
}
