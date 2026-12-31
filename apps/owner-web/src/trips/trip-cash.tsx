import type { components } from "@marketplace/api-client";
import { Button, Panel } from "@marketplace/design-system";
import { amount } from "@marketplace/shared-types";
import { api, Failure, Field, MoveTable, useChange, useDates, useMoney, Waiting } from "@marketplace/web-core";
import { useQuery } from "@tanstack/react-query";
import { type SyntheticEvent, useState } from "react";
import { useTranslation } from "react-i18next";
import { tripErrors } from "./trips";

type CashInput = components["schemas"]["CashInput"];

/** Cash of one trip and who took it. Shown only when a passenger pays the driver. */
export function TripCash({ trip }: { trip: string }) {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  const money = useMoney();
  const path = { params: { path: { id: trip } } };
  const { data, error, refetch } = useQuery({
    // Below the key of trips, so that every change of a trip loads it again.
    queryKey: ["trips", trip, "cash"],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/trips/{id}/cash", { ...path, signal })).data,
    refetchInterval: 30_000,
    retry: false,
  });
  if (!data) return <Waiting part error={error} retry={refetch} own={tripErrors} />;
  if (data.passengers.length === 0) return null;
  const open = data.passengers.filter((one) => one.outstanding > 0);
  return (
    <Panel title={t("cashTitle")}>
      <MoveTable
        head={["ticketPassenger", "cashDue", "cashDone", "cashOpen", "cashTaken"]}
        rows={data.passengers.map((one) => ({
          key: one.booking,
          cells: [
            <span key="who" className="flex flex-col">
              <span className="font-semibold">{one.fullName}</span>
              <span className="text-sm text-muted">{one.booking}</span>
            </span>,
            money(one.due),
            money(one.collected),
            <strong key="open">{money(one.outstanding)}</strong>,
            <ul key="taken">
              {one.taken.map((taken) => (
                <li key={taken.reference}>{[taken.by, money(taken.amount), dayTime(taken.at), taken.reference].filter(Boolean).join(", ")}</li>
              ))}
            </ul>,
          ],
        }))}
      />
      <p className="text-sm text-muted">{t("cashShort")}</p>
      {open.length > 0 && !data.mayCollect && <p>{t("cashLater")}</p>}
      {open.length > 0 && data.mayCollect && <Record key={open.map((one) => one.booking).join()} trip={trip} open={open} />}
    </Panel>
  );
}

/** For a driver whose phone did not work. */
function Record({ trip, open }: { trip: string; open: components["schemas"]["CashPassenger"][] }) {
  const { t } = useTranslation();
  const [booking, setBooking] = useState(open[0]?.booking ?? "");
  const [sum, setSum] = useState("");
  const [checked, setChecked] = useState(false);
  // A request that is sent again after a lost answer keeps its id, so that the cash counts once.
  const [id, setId] = useState(() => crypto.randomUUID());
  const save = useChange((body: CashInput) => api.POST("/api/v1/trips/{id}/cash", { params: { path: { id: trip } }, body }));
  const missed = useChange((of: string) => api.POST("/api/v1/trips/{id}/missed", { params: { path: { id: trip } }, body: { booking: of } }));
  const [sure, setSure] = useState(false);
  const received = amount(sum);
  const change = (set: (text: string) => void) => (event: { target: { value: string } }) => {
    set(event.target.value);
    setSure(false);
    setId(crypto.randomUUID());
  };
  const submit = (event: SyntheticEvent) => {
    event.preventDefault();
    setChecked(true);
    if (!received) return;
    save.mutate(
      { id, booking, amount: received },
      {
        onSuccess: () => {
          setSum("");
          setChecked(false);
          setId(crypto.randomUUID());
        },
      },
    );
  };
  return (
    <form noValidate onSubmit={submit} className="flex flex-col gap-3 rounded-xl bg-canvas p-4">
      <p className="text-muted">{t("cashRecordHelp")}</p>
      <div className="grid gap-4 sm:grid-cols-2">
        <Field label={t("ticketPassenger")}>
          {(props) => (
            <select {...props} value={booking} onChange={change(setBooking)}>
              {open.map((one) => (
                <option key={one.booking} value={one.booking}>
                  {`${one.fullName}, ${one.booking}`}
                </option>
              ))}
            </select>
          )}
        </Field>
        <Field label={t("cashField")} inputMode="decimal" value={sum} onChange={change(setSum)} error={checked && !received ? t("errorAmount") : undefined} />
      </div>
      <Failure error={save.error ?? missed.error} own={tripErrors} />
      {sure && <p>{t("boardMissedHelp")}</p>}
      <div className="flex flex-wrap gap-3">
        <Button type="submit" disabled={save.isPending || missed.isPending}>
          {t("cashRecord")}
        </Button>
        {!open.find((one) => one.booking === booking)?.collected && (
          <Button
            type="button"
            variant={sure ? "primary" : "outline"}
            disabled={save.isPending || missed.isPending}
            onClick={() => (sure ? missed.mutate(booking) : setSure(true))}
          >
            {t(sure ? "boardMissedYes" : "boardMissed")}
          </Button>
        )}
      </div>
    </form>
  );
}
