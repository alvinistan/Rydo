import { outline, project } from "./sri-lanka";

export interface MapStop {
  name: string;
  latitude: number;
  longitude: number;
}

type Point = [number, number];

/** How many stops lie behind a vehicle that is on the line from one of them to the next. */
export function passed(stops: Point[], at: Point) {
  let best = Infinity;
  let count = 1;
  stops.slice(1).forEach((b, i) => {
    const a = stops[i]!;
    const length = (b[0] - a[0]) ** 2 + (b[1] - a[1]) ** 2;
    const part = length ? Math.min(1, Math.max(0, ((at[0] - a[0]) * (b[0] - a[0]) + (at[1] - a[1]) * (b[1] - a[1])) / length)) : 0;
    const off = Math.hypot(at[0] - a[0] - part * (b[0] - a[0]), at[1] - a[1] - part * (b[1] - a[1]));
    if (off < best) {
      best = off;
      count = i + 1;
    }
  });
  return count;
}

/** The route drawn on the island. It needs no map provider, and shows the way between the stops and not the exact road. */
export function RouteMap({ stops, at, label }: { stops: MapStop[]; at?: { latitude: number; longitude: number }; label: string }) {
  const points = stops.map((stop) => project(stop.latitude, stop.longitude));
  const van = at && project(at.latitude, at.longitude);
  const all = van ? [...points, van] : points;
  const xs = all.map((point) => point[0]);
  const ys = all.map((point) => point[1]);
  // Room around the route, and never so near that nobody sees where on the island it is.
  const width = Math.max(220, (Math.max(...xs) - Math.min(...xs)) * 1.5, (Math.max(...ys) - Math.min(...ys)) * 1.3);
  const left = (Math.max(...xs) + Math.min(...xs) - width) / 2;
  const top = (Math.max(...ys) + Math.min(...ys) - width) / 2;
  const unit = width / 400;
  const behind = van ? passed(points, van) : 0;
  const line = (list: Point[]) => list.map((point) => point.join(",")).join(" ");
  // The two ends first. Names that would lie on top of others are left out.
  const named: number[] = [];
  for (const i of [points.length - 1, 0, ...points.keys()]) {
    if (!named.some((other) => i === other || (Math.abs(points[i]![1] - points[other]![1]) < 20 * unit && Math.abs(points[i]![0] - points[other]![0]) < 130 * unit))) named.push(i);
  }
  return (
    <svg role="img" aria-label={label} viewBox={`${left} ${top} ${width} ${width}`} className="block aspect-square w-full rounded-2xl bg-[#d6e4f7]">
      <path d={outline} fill="#ffffff" />
      <polyline points={line(van ? [van, ...points.slice(behind)] : points)} fill="none" stroke="#2563eb" strokeWidth={4 * unit} strokeDasharray={`${unit} ${9 * unit}`} strokeLinecap="round" />
      {van && <polyline points={line([...points.slice(0, behind), van])} fill="none" stroke="#2563eb" strokeWidth={6 * unit} strokeLinejoin="round" strokeLinecap="round" />}
      {points.map(([x, y], i) => {
        const right = x < left + width * 0.55;
        return (
          <g key={i}>
            <circle cx={x} cy={y} r={5.5 * unit} fill="#ffffff" stroke="#12233f" strokeWidth={3 * unit} />
            {named.includes(i) && (
              <text x={x + (right ? 13 : -13) * unit} y={y + 5 * unit} textAnchor={right ? "start" : "end"} fontSize={15 * unit} fontWeight={600} fill="#12233f">
                {stops[i]!.name}
              </text>
            )}
          </g>
        );
      })}
      {van && (
        <>
          <circle cx={van[0]} cy={van[1]} r={20 * unit} fill="#2563eb" opacity={0.22} />
          <circle data-van cx={van[0]} cy={van[1]} r={10 * unit} fill="#2563eb" stroke="#ffffff" strokeWidth={3 * unit} />
        </>
      )}
    </svg>
  );
}
