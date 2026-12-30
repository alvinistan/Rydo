/** Names and values in two columns. Rows without a value are left out. */
export function Facts({ rows }: { rows: [name: string, value: string | undefined][] }) {
  return (
    <dl className="flex flex-col gap-2">
      {rows.map(
        ([name, value]) =>
          value && (
            <div key={name} className="flex flex-wrap justify-between gap-x-4">
              <dt className="text-muted">{name}</dt>
              <dd className="min-w-0 font-semibold wrap-anywhere">{value}</dd>
            </div>
          ),
      )}
    </dl>
  );
}
