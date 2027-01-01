import { Button, Facts, Panel, Status } from "@marketplace/design-system";
import { api, Failure, SeatPlan, type Trip, type TripSeats, useChange, useTripSeats, Waiting } from "@marketplace/web-core";
import { useState } from "react";
import { useTranslation } from "react-i18next";
import { tripErrors } from "./trips";

type Place = TripSeats["places"][number];
const closedIn = (places: Place[]) => places.filter((seat) => seat.state === "BLOCKED").map((seat) => seat.label);

/** What is for sale on this trip, what is booked and what is left. The company can change the seats that nobody has. */
export function TripSeatsPanel({ trip }: { trip: Trip }) {
  const seats = useTripSeats(trip.id);
  const { t } = useTranslation();
  if (!seats.data) return <Waiting part error={seats.error} retry={seats.refetch} own={tripErrors} />;
  return (
    <Panel title={t("openSeatsTitle")}>
      {/* The key starts the choice again when somebody has booked or the seats were saved. */}
      <Seats key={JSON.stringify(seats.data)} trip={trip} seats={seats.data} />
    </Panel>
  );
}

function Seats({ trip, seats }: { trip: Trip; seats: TripSeats }) {
  const { t } = useTranslation();
  const before = closedIn(seats.places);
  const [closed, setClosed] = useState(before);
  const save = useChange((closedSeats: string[]) => api.PUT("/api/v1/trips/{id}/seats", { params: { path: { id: trip.id } }, body: { closedSeats } }));
  const now = seats.places.map((seat): Place => (seat.state === "AVAILABLE" || seat.state === "BLOCKED" ? { ...seat, state: closed.includes(seat.label) ? "BLOCKED" : "AVAILABLE" } : seat));
  const changed = closed.length !== before.length || closed.some((label) => !before.includes(label));
  const open = seats.totalSeats - closed.length;
  return (
    <div className="flex flex-wrap items-start gap-x-10 gap-y-5">
      <div className="flex min-w-0 flex-[1_1_260px] flex-col gap-3">
        <Facts
          rows={[
            [t("ownPlate"), trip.vehicle.registrationNumber],
            [t("ownPassengerSeats"), String(seats.totalSeats)],
            [t("seatsAvailable"), String(open)],
            [t("seatsUnavailable"), String(closed.length)],
            [t("seatsBooked"), String(seats.booked)],
            [t("seatsHeld"), seats.held === 0 ? undefined : String(seats.held)],
            [t("seatsLeft"), String(open - seats.booked - seats.held)],
            [t("openSeatsChoice"), t(seats.ownSeats ? "openSeatsOwn" : "openSeatsAsVan")],
          ]}
        />
        {seats.canChange && <p className="text-sm text-muted">{t("openSeatsHelp")}</p>}
        {seats.canChange && seats.booked + seats.held > 0 && <p className="text-sm text-muted">{t("openSeatsBookedStay")}</p>}
      </div>
      <div className="flex min-w-0 flex-col items-center gap-3">
        {seats.canChange ? (
          <SeatPlan
            seats={now}
            canPick={(seat) => seat.state === "AVAILABLE" || seat.state === "BLOCKED"}
            onPick={({ label }) => {
              save.reset();
              setClosed(closed.includes(label) ? closed.filter((one) => one !== label) : [...closed, label]);
            }}
          />
        ) : (
          <SeatPlan seats={now} title={t("openSeatsPlan")} />
        )}
        <Failure error={save.error} own={tripErrors} />
        {open === 0 && (
          <p role="alert" className="text-sm text-danger">
            {t("errorNoSeatsOpen")}
          </p>
        )}
        <div aria-live="polite">{save.isSuccess && <Status tone="success">{t("saved")}</Status>}</div>
        {seats.canChange && (
          <Button disabled={!changed || open === 0 || save.isPending} onClick={() => save.mutate(closed)}>
            {t("openSeatsSave")}
          </Button>
        )}
      </div>
    </div>
  );
}
