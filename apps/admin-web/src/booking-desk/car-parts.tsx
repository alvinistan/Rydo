import { Button, Facts, Panel, Status } from "@marketplace/design-system";
import { api, Field, useMoney, Waiting } from "@marketplace/web-core";
import { useQuery } from "@tanstack/react-query";
import { useState } from "react";
import { useTranslation } from "react-i18next";
import { Link } from "react-router";
import { Step, type Way, Ways } from "./actions";
import { errors, usePassengerOfCar } from "./api";

/** Who booked seats in a shared car. */
export function CarPassenger({ reference }: { reference: string }) {
  const { t } = useTranslation();
  const { data, error, refetch } = usePassengerOfCar(reference);
  return (
    <Panel title={t("ticketPassenger")}>
      {!data ? (
        <Waiting part error={error} retry={refetch} own={errors} />
      ) : (
        <>
          <Facts
            rows={[
              [t("ticketPassenger"), data.fullName ?? t("manageNoName")],
              [t("phoneNumber"), data.phone],
              [t("nicNumber"), data.nicEnding && t("manageNicEnding", { ending: data.nicEnding })],
            ]}
          />
          <Link to={`/bookings?person=${data.id}`} className="inline-flex min-h-11 items-center self-start font-semibold text-blue-dark underline">
            {t("manageToPerson")}
          </Link>
          <p className="text-sm text-muted">{t("manageWarning")}</p>
        </>
      )}
    </Panel>
  );
}

const loadBack = (reference: string, percent: number | undefined) => ({
  queryKey: ["desk", "car-back", reference, percent],
  queryFn: async ({ signal }: { signal: AbortSignal }) =>
    (await api.GET("/api/v1/admin/car-sharing/bookings/{reference}/refund", { params: { path: { reference }, query: percent === undefined ? {} : { percent } }, signal })).data,
  retry: false,
});

/** Seats in shared cars can be cancelled, but not moved or held. */
export function CarActions({ reference }: { reference: string }) {
  const { t } = useTranslation();
  const [open, setOpen] = useState(false);
  const [done, setDone] = useState(false);
  const { data, error, refetch } = useQuery(loadBack(reference, undefined));
  return (
    <>
      <Panel title={t("manageWhat")}>
        <div aria-live="polite">{done && <Status tone="success">{t("manageDidCancel")}</Status>}</div>
        {!data ? (
          <Waiting part error={error} retry={refetch} own={errors} />
        ) : data.possible ? (
          <Button variant="outline" className="self-start aria-pressed:border-blue aria-pressed:bg-blue/10" aria-pressed={open} onClick={() => setOpen(true)}>
            {t("manageCancel")}
          </Button>
        ) : (
          <p className="text-muted">{t("manageNothing")}</p>
        )}
      </Panel>
      {open && data?.possible && <CarCancel reference={reference} paid={data.paid} percent={data.percent} refund={data.refund} done={() => setDone(true)} />}
    </>
  );
}

function CarCancel({ reference, paid, percent, refund, done }: { reference: string; paid: number; percent: number; refund: number; done: () => void }) {
  const { t } = useTranslation();
  const money = useMoney();
  const [way, setWay] = useState<Way>("POLICY");
  const [typed, setTyped] = useState("");
  const valid = /^\d+(\.\d{1,2})?$/.test(typed.trim()) && Number(typed) <= 100;
  const own = way === "FULL" ? 100 : way === "OTHER" && valid ? Number(typed) : undefined;
  // The server counts the amount, so that the admin confirms exactly what is sent.
  const other = useQuery({ ...loadBack(reference, own), enabled: own !== undefined });
  const back = way === "POLICY" ? refund : own === undefined ? undefined : other.data?.refund;
  return (
    <Step
      title={t("manageCancel")}
      button={t("manageCancel")}
      question={t("manageCancelAsk", { amount: money(back ?? 0) })}
      yes="manageCancelYes"
      ready={back !== undefined}
      run={(reason) =>
        api.POST("/api/v1/admin/car-sharing/bookings/{reference}/cancel", {
          params: { path: { reference } },
          body: { ...(own === undefined ? {} : { percent: own }), refund: back ?? 0, reason },
        })
      }
      done={done}
    >
      {paid === 0 ? (
        <p>{t("manageNoMoney")}</p>
      ) : (
        <Ways way={way} choose={setWay} note={{ POLICY: `${percent}%, ${money(refund)}`, FULL: money(paid), OTHER: t("manageAtMost", { amount: money(paid) }) }} />
      )}
      {way === "OTHER" && (
        <>
          <Field
            label={t("managePercent")}
            inputMode="decimal"
            value={typed}
            onChange={(event) => setTyped(event.target.value)}
            error={typed && !valid ? t("errorNumber") : undefined}
          />
          {back !== undefined && <p aria-live="polite">{t("manageBack", { amount: money(back) })}</p>}
        </>
      )}
    </Step>
  );
}
