/**
 * The load targets of the brief: 100 active passengers, 50 bookings at once on one trip, 100 vans that send their location, 500 vans and
 * 1,000 trips a day in the database. Needs a server that runs with the settings of e2e/people.ts, and load/data.sql. See docs/testing/test-plan.md.
 */
import { createHmac, randomUUID } from "node:crypto";
import { backendSettings, query } from "../e2e/people.ts";

const API = process.env.API_URL ?? "http://localhost:8080";
const SECONDS = Number(process.env.LOAD_SECONDS ?? 60);
/** As often as the real app. */
const VAN_SECONDS = Number(process.env.VAN_SECONDS ?? 10);
const times = new Map<string, number[]>();
const problems = new Map<string, number>();

function token(user: string, ...roles: string[]) {
  const now = Math.floor(Date.now() / 1000);
  const part = (value: object) => Buffer.from(JSON.stringify(value)).toString("base64url");
  const text = `${part({ alg: "HS256" })}.${part({ iss: "marketplace", sub: user, iat: now, exp: now + 3600, roles })}`;
  return `${text}.${createHmac("sha256", backendSettings.TOKEN_SECRET).update(text).digest("base64url")}`;
}

/** Everything that is neither a success nor a refusal the caller expects counts as a problem. */
async function call(name: string, who: string | null, path: string, body?: unknown, expected: string[] = []) {
  const start = performance.now();
  const answer = await fetch(`${API}/api/v1${path}`, {
    method: body === undefined ? "GET" : "POST",
    headers: { "Content-Type": "application/json", "Idempotency-Key": randomUUID(), ...(who && { Authorization: `Bearer ${who}` }) },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  const text = await answer.text();
  times.set(name, [...(times.get(name) ?? []), performance.now() - start]);
  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  const json: any = text ? JSON.parse(text) : null;
  if (!answer.ok && !expected.includes(json?.code)) {
    const key = `${name}: ${answer.status} ${json?.code ?? ""}`;
    problems.set(key, (problems.get(key) ?? 0) + 1);
  }
  return { ok: answer.ok, code: json?.code as string | undefined, json };
}

function report(title: string) {
  console.log(`\n${title}`);
  for (const [name, list] of times) {
    const sorted = list.toSorted((a, b) => a - b);
    const at = (share: number) => Math.round(sorted[Math.min(sorted.length - 1, Math.floor(sorted.length * share))] ?? 0);
    console.log(`  ${name.padEnd(16)} ${String(list.length).padStart(6)} calls  median ${at(0.5)} ms  95% ${at(0.95)} ms  99% ${at(0.99)} ms  slowest ${at(1)} ms`);
  }
  times.clear();
}

const wait = (ms: number) => new Promise((done) => setTimeout(done, ms));
const pick = <T>(list: T[]) => list[Math.floor(Math.random() * list.length)] as T;
const rows = (sql: string) => query(sql).split("\n").filter(Boolean).map((line) => line.split("|"));

const passengers = rows("SELECT id FROM users WHERE phone LIKE '+9471%' ORDER BY phone").map(([id]) => token(id as string, "PASSENGER"));
const pairs = rows("SELECT DISTINCT origin_id, destination_id FROM trips WHERE reference LIKE 'TR-L%'");
const days = rows("SELECT DISTINCT (departs_at AT TIME ZONE 'Asia/Colombo')::date FROM trips WHERE reference LIKE 'TR-L%-0' AND reference NOT LIKE '%-0-0'").flat();
const TAKEN = ["SEAT_TAKEN"];

type Trip = { id: string; stops: { id: string }[] };
const seatBody = (trip: Trip, seats: number[]) => ({
  tripId: trip.id, pickupStopId: trip.stops[0]?.id, dropoffStopId: trip.stops.at(-1)?.id,
  passengers: seats.map((seatNo) => ({ seatNo, fullName: "Load Passenger", phone: "+94775550142", woman: false })),
});
const stopsOf = (where: string): Trip[] =>
  rows(`SELECT t.id, a.id, b.id FROM trips t JOIN trip_stops a ON a.trip_id = t.id AND a.stop_no = 1 JOIN trip_stops b ON b.trip_id = t.id AND b.stop_no = 2 WHERE ${where} ORDER BY t.reference`)
    .map(([id, a, b]) => ({ id: id as string, stops: [{ id: a as string }, { id: b as string }] }));

async function pay(who: string, booking: string) {
  const payment = await call("start payment", who, "/payments/initialize", { bookingId: booking, transferNotice: "2026-12" });
  return payment.ok && (await call("pay", who, `/payments/${payment.json.id}/test-result`, { paid: true })).ok;
}

// ---- 100 passengers and 100 vans on the road, together

const running = stopsOf("t.reference LIKE 'TR-L%-0-0'").slice(0, 100);
const booked = await Promise.all(running.map(async (trip, n) => {
  const booking = await call("prepare", passengers[200 + n] as string, "/bookings", seatBody(trip, [1]));
  if (!(await pay(passengers[200 + n] as string, booking.json.id))) throw new Error("A booking for the vans on the road was not paid");
  return booking.json.id as string;
}));
query(`UPDATE trips SET departs_at = now() - interval '1 minute', arrives_at = now() + interval '8 hours', occupied = tstzrange(now() - interval '1 minute', now() + interval '8 hours 30 minutes') WHERE reference LIKE 'TR-L%-0-0'`);
const drivers = new Map(rows("SELECT a.trip_id, d.user_id FROM trip_assignments a JOIN drivers d ON d.id = a.driver_id JOIN trips t ON t.id = a.trip_id WHERE t.reference LIKE 'TR-L%-0-0'")
  .map(([trip, user]) => [trip as string, token(user as string, "PASSENGER", "OWNER", "DRIVER")]));
await Promise.all(running.map((trip) => call("start trip", drivers.get(trip.id) as string, `/driver/trips/${trip.id}/start`, {})));
report("Preparing: 100 paid bookings and trips started at once");

const end = Date.now() + SECONDS * 1000;
let sales = 0;
let news = 0;
let lost = 0;

async function passenger(who: string) {
  await wait(Math.random() * 2000);
  while (Date.now() < end) {
    const [from, to] = pick(pairs) as [string, string];
    const found = await call("search", null, `/trips/search?from=${from}&to=${to}&date=${pick(days)}&passengers=1`);
    await wait(1000 + Math.random() * 1000);
    if (!found.ok || found.json.length === 0) continue;
    const trip = await call("open a trip", null, `/trips/${pick<Trip>(found.json).id}/offer`);
    await wait(1000 + Math.random() * 1000);
    const free = trip.json?.seats?.filter((seat: { state: string }) => seat.state === "AVAILABLE") ?? [];
    if (!trip.ok || free.length === 0) continue;
    const booking = await call("book a seat", who, "/bookings", seatBody({ id: trip.json.offer.id, stops: trip.json.stops }, [pick<{ seatNo: number }>(free).seatNo]), TAKEN);
    if (booking.ok && (await pay(who, booking.json.id))) sales++;
    await call("my trips", who, "/bookings");
    await wait(1000 + Math.random() * 1000);
  }
}

async function van(trip: string) {
  await wait(Math.random() * VAN_SECONDS * 1000);
  for (let step = 0; Date.now() < end; step++) {
    const started = Date.now();
    await call("send location", drivers.get(trip) as string, `/driver/trips/${trip}/location`, { points: [{ latitude: 6.93 + step / 1000, longitude: 79.86, accuracyM: 8, ageMs: 0 }] });
    await wait(Math.max(0, VAN_SECONDS * 1000 - (Date.now() - started)));
  }
}

async function watcher(booking: string, who: string) {
  const view = await call("open the map", who, `/bookings/${booking}/tracking`);
  const socket = new WebSocket(`${API.replace("http", "ws")}/api/v1/live`);
  socket.onopen = () => socket.send(view.json.ticket);
  socket.onmessage = () => news++;
  socket.onclose = () => { if (Date.now() < end) lost++; };
  await wait(end - Date.now());
  socket.close();
}

await Promise.all([
  ...passengers.slice(0, 100).map(passenger),
  ...running.map((trip) => van(trip.id)),
  ...booked.map((booking, n) => watcher(booking, passengers[200 + n] as string)),
]);
report(`${SECONDS} seconds with 100 passengers, 100 vans and 100 people at the live map`);
console.log(`  ${sales} seats sold and paid, ${news} live messages, ${lost} live connections lost`);

// ---- 50 at once on one trip that nobody has booked yet

const [same, crowded] = stopsOf("t.reference LIKE 'TR-L%-20-0' AND NOT EXISTS (SELECT 1 FROM trip_seats s WHERE s.trip_id = t.id AND s.state <> 'AVAILABLE')") as [Trip, Trip];
const first = await Promise.all(passengers.slice(0, 50).map((who) => call("same seat", who, "/bookings", seatBody(same, [1]), TAKEN)));
const spread = await Promise.all(passengers.slice(0, 50).map((who, n) => call("same trip", who, "/bookings", seatBody(crowded, [(n % 9) + 1]), TAKEN)));
console.log(`50 people, one seat: ${first.filter((a) => a.ok).length} got it. Refusals: ${[...new Set(first.map((a) => a.code).filter(Boolean))]}`);
console.log(`50 people, 9 seats: ${spread.filter((a) => a.ok).length} got one.`);
report("50 bookings at once on one trip");

const twice = query("SELECT count(*) FROM (SELECT trip_id, seat_no FROM booking_seats WHERE released_at IS NULL GROUP BY 1, 2 HAVING count(*) > 1) x");
console.log(`\nSeats sold twice: ${twice}`);
console.log(problems.size ? `Problems:\n${[...problems].map(([name, n]) => `  ${n} x ${name}`).join("\n")}` : "Problems: none");
if (problems.size || twice !== "0" || first.filter((a) => a.ok).length !== 1 || spread.filter((a) => a.ok).length !== 9 || lost) process.exit(1);
