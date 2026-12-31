import { Panel, Pill } from "@marketplace/design-system";
import { AnswerPill, api, MoveTable, useMoney, usePlaceName, Waiting } from "@marketplace/web-core";
import { useQuery } from "@tanstack/react-query";
import { useTranslation } from "react-i18next";
import { tripErrors } from "./trips";

/** Who travels, and what the company gets for each seat. */
export function TripPassengers({ trip }: { trip: string }) {
  const { t } = useTranslation();
  const { name } = usePlaceName();
  const money = useMoney();
  const { data, error, refetch } = useQuery({
    queryKey: ["trips", trip, "passengers"],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/trips/{id}/passengers", { params: { path: { id: trip } }, signal })).data ?? [],
    refetchInterval: 30_000,
    retry: false,
  });
  const { data: boarding } = useQuery({
    queryKey: ["trips", trip, "boarding"],
    queryFn: async ({ signal }) => (await api.GET("/api/v1/trips/{id}/boarding", { params: { path: { id: trip } }, signal })).data,
    refetchInterval: 30_000,
    retry: false,
  });
  const aboard = new Set(boarding?.seats.filter((seat) => seat.boardedAt).map((seat) => `${seat.booking} ${seat.seat ?? ""}`));
  if (!data) return <Waiting part error={error} retry={refetch} own={tripErrors} />;
  if (data.length === 0) return null;
  return (
    <Panel title={t("goPassengers")}>
      <MoveTable
        head={["tripSeat", "ticketPassenger", "ownPhone", "moveGetsOn", "moveYouReceive"]}
        rows={data.map((person) => ({
          key: `${person.booking} ${person.seat ?? ""}`,
          cells: [
            person.seat ?? t("hirePeople", { count: person.people }),
            <span key="name" className="flex flex-wrap items-center gap-2">
              {person.fullName}
              {person.missed && <Pill tone="bad">{t("boardMissed")}</Pill>}
              {aboard.has(`${person.booking} ${person.seat ?? ""}`) && <Pill tone="good">{t("boardAboard")}</Pill>}
              {person.cash && <Pill tone="plain">{t("cashPill")}</Pill>}
              {person.moved && <Pill tone="plain">{t("moveMovedHere")}</Pill>}
              {person.moved === "WAITING" && person.answerBy && <AnswerPill answer={person.moved} until={person.answerBy} />}
            </span>,
            person.phone,
            name(person.pickup.place),
            money(person.companyGets),
          ],
        }))}
      />
      {data.some((person) => person.moved) && <p className="text-sm text-muted">{t("moveReceiveHelp")}</p>}
    </Panel>
  );
}
