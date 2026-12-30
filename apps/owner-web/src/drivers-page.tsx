import { Button, cn, Panel, Pill } from "@marketplace/design-system";
import { parseMobileNumber } from "@marketplace/shared-types";
import {
  api,
  CheckPill,
  type Company,
  type Driver,
  Failure,
  Field,
  useChange,
  useCompany,
  useDates,
  useDrivers,
  useVehicles,
  type Vehicle,
  Waiting,
} from "@marketplace/web-core";
import { useState } from "react";
import { useTranslation } from "react-i18next";
import { MyLicence } from "./my-licence";
import { NoCompany } from "./no-company";
import { vanOf } from "./todo";

const errors = {
  DRIVER_HAS_COMPANY: "errorDriverTaken",
  DRIVER_HAS_VEHICLE: "errorDriverBusy",
  DRIVER_SUSPENDED: "errorDriverUnavailable",
  DATES_WRONG: "errorDates",
  LEAVE_OVERLAPS: "errorLeave",
  DRIVER_HAS_TRIPS: "errorLeaveTrip",
} as const;

export function DriversPage() {
  const { t } = useTranslation();
  const company = useCompany();
  const drivers = useDrivers(Boolean(company.data));
  const vehicles = useVehicles(Boolean(company.data));
  if (company.data === null) return <NoCompany />;
  if (!company.data || !drivers.data || !vehicles.data) {
    return (
      <Waiting
        error={company.error ?? drivers.error ?? vehicles.error}
        retry={() => (company.data ? Promise.all([drivers.refetch(), vehicles.refetch()]) : company.refetch())}
      />
    );
  }
  const self = drivers.data.find((d) => d.self && d.state !== "INACTIVE");
  // Before joining, the own invitation is known by its number.
  const invitedSelf = self ?? drivers.data.find((d) => d.phone === company.data?.phone && d.state !== "INACTIVE");
  return (
    <div className="flex max-w-5xl flex-col gap-5">
      <h1 className="text-2xl font-bold">{t("ownDrivers")}</h1>
      <DriverTable drivers={drivers.data} vehicles={vehicles.data} />
      {invitedSelf ? <MyLicence /> : <DriveMyself company={company.data} />}
      <Invite vehicles={vehicles.data} />
    </div>
  );
}

function DriverTable({ drivers, vehicles }: { drivers: Driver[]; vehicles: Vehicle[] }) {
  const { t } = useTranslation();
  const [chosen, setChosen] = useState<string>();
  const cell = "border-b border-line px-5 py-3 text-left align-middle";
  const driver = drivers.find((d) => d.id === chosen);
  return (
    <Panel title={t("ownDriverList")} className="p-0">
      {drivers.length === 0 ? (
        <p className="p-5 text-muted">{t("ownDriverNone")}</p>
      ) : (
        <div className="relative overflow-x-auto">
          <table className="w-full min-w-2xl border-collapse">
            <thead className="bg-canvas text-sm text-muted">
              <tr>
                {(["ownDriver", "ownVan", "ownLicence", "ownState"] as const).map((column) => (
                  <th key={column} scope="col" className={cn(cell, "font-semibold")}>
                    {t(column)}
                  </th>
                ))}
                <td className={cell} />
              </tr>
            </thead>
            <tbody>
              {drivers.map((d) => (
                <tr key={d.id}>
                  <td className={cell}>
                    <span className="block font-semibold">{d.self ? t("ownDriverYou", { name: d.fullName }) : d.fullName}</span>
                    <span className="text-sm text-muted">{d.phone}</span>
                  </td>
                  <td className={cell}>{vanOf(d, vehicles)?.registrationNumber ?? t("ownNone")}</td>
                  <td className={cell}>{d.joined ? <CheckPill status={d.verificationStatus} /> : <Pill tone="plain">{t("ownInvited")}</Pill>}</td>
                  <td className={cell}>
                    <StatePill driver={d} />
                  </td>
                  <td className={cn(cell, "text-right")}>
                    {d.state !== "INACTIVE" && (
                      <Button variant="outline" aria-expanded={chosen === d.id} aria-label={`${t("ownManage")}: ${d.fullName}`} onClick={() => setChosen(chosen === d.id ? undefined : d.id)}>
                        {t("ownManage")}
                      </Button>
                    )}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
      {driver && <Manage key={driver.id} driver={driver} onGone={() => setChosen(undefined)} />}
    </Panel>
  );
}

function StatePill({ driver }: { driver: Driver }) {
  const { t } = useTranslation();
  if (driver.state === "INACTIVE") return <Pill tone="plain">{t("ownLeft")}</Pill>;
  if (driver.state === "SUSPENDED") return <CheckPill status="SUSPENDED" />;
  if (driver.state === "UNAVAILABLE") return <Pill tone="wait">{t("ownAway")}</Pill>;
  return driver.canDrive ? <Pill tone="good">{t("ownCanDrive")}</Pill> : <Pill tone="wait">{t("ownCannotDrive")}</Pill>;
}

/** Days off, and the end of the work for this company. */
function Manage({ driver, onGone }: { driver: Driver; onGone: () => void }) {
  const { t } = useTranslation();
  const { day, today } = useDates();
  const [from, setFrom] = useState("");
  const [to, setTo] = useState("");
  const [sure, setSure] = useState(false);
  const path = { params: { path: { id: driver.id } } };
  const add = useChange(() => api.POST("/api/v1/drivers/{id}/availability", { ...path, body: { from, to } }));
  const cancel = useChange((leaveId: string) => api.DELETE("/api/v1/drivers/{id}/availability/{leaveId}", { params: { path: { id: driver.id, leaveId } } }));
  const remove = useChange(() => api.DELETE("/api/v1/drivers/{id}", path));
  return (
    <section aria-label={driver.fullName} className="flex flex-col gap-4 border-t border-line bg-canvas p-5">
      <h3 className="font-bold">
        {t("daysOff")}: {driver.fullName}
      </h3>
      {driver.leave.length === 0 && <p className="text-muted">{t("daysOffNone")}</p>}
      {driver.leave.map((leave) => {
        const dates = t("ownDates", { from: day(leave.from), until: day(leave.to) });
        return (
          <div key={leave.id} className="flex flex-wrap items-center gap-3">
            <span className="font-semibold">{dates}</span>
            <Button variant="outline" disabled={cancel.isPending} aria-label={`${t("ownRemove")}: ${dates}`} onClick={() => cancel.mutate(leave.id)}>
              {t("ownRemove")}
            </Button>
          </div>
        );
      })}
      <div className="flex flex-wrap items-end gap-3">
        <Field label={t("ownLeaveFrom")} type="date" min={today} value={from} onChange={(e) => setFrom(e.target.value)} />
        <Field label={t("ownLeaveTo")} type="date" min={from || today} value={to} onChange={(e) => setTo(e.target.value)} />
        <Button variant="outline" disabled={!from || !to || add.isPending} onClick={() => add.mutate()}>
          {t("ownLeaveAdd")}
        </Button>
      </div>
      <Failure error={add.error ?? cancel.error ?? remove.error} own={errors} />
      {sure ? (
        <div role="alertdialog" aria-label={t("ownDriverRemove")} className="flex flex-wrap items-center gap-3">
          <span className="font-semibold">{t("ownDriverRemoveSure", { name: driver.fullName })}</span>
          <Button disabled={remove.isPending} onClick={() => remove.mutate(undefined, { onSuccess: onGone })}>
            {t("ownRemove")}
          </Button>
          <Button variant="outline" onClick={() => setSure(false)}>
            {t("ownCancel")}
          </Button>
        </div>
      ) : (
        <Button variant="outline" className="self-start" onClick={() => setSure(true)}>
          {t("ownDriverRemove")}
        </Button>
      )}
    </section>
  );
}

function DriveMyself({ company }: { company: Company }) {
  const { t } = useTranslation();
  const add = useChange(() => api.POST("/api/v1/drivers", { body: { fullName: company.fullName, phone: company.phone } }));
  return (
    <Panel title={t("ownIDrive")}>
      <p className="text-muted">{t("ownIDriveHelp")}</p>
      <Failure error={add.error} own={errors} />
      <Button variant="outline" className="self-start" disabled={add.isPending} onClick={() => add.mutate()}>
        {t("ownIDrive")}
      </Button>
    </Panel>
  );
}

function Invite({ vehicles }: { vehicles: Vehicle[] }) {
  const { t } = useTranslation();
  const [name, setName] = useState("");
  const [phone, setPhone] = useState("");
  const [vehicleId, setVehicleId] = useState("");
  const [checked, setChecked] = useState(false);
  const number = parseMobileNumber(phone);
  const invite = useChange(async (input: { fullName: string; phone: string }) => {
    const { data } = await api.POST("/api/v1/drivers", { body: input });
    // From here on the driver exists, whatever happens with the van.
    setName("");
    setPhone("");
    setChecked(false);
    if (data && vehicleId) {
      await api.POST("/api/v1/vehicles/{id}/driver-assignments/primary", { params: { path: { id: vehicleId } }, body: { driverId: data.id } });
      setVehicleId("");
    }
  });
  const free = vehicles.filter((v) => !v.drivers.some((d) => d.role === "PRIMARY" && d.current));
  return (
    <Panel title={t("ownDriverAdd")}>
      <form
        noValidate
        className="flex flex-col gap-4"
        onSubmit={(event) => {
          event.preventDefault();
          setChecked(true);
          if (name.trim() && number) invite.mutate({ fullName: name.trim(), phone: number });
        }}
      >
        <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
          <Field label={t("fullName")} autoComplete="off" maxLength={100} value={name} onChange={(e) => setName(e.target.value)} error={checked && !name.trim() ? t("errorFullName") : undefined} />
          <Field label={t("phoneNumber")} prefix="+94" type="tel" autoComplete="off" value={phone} onChange={(e) => setPhone(e.target.value)} error={checked && !number ? t("errorPhone") : undefined} />
          <Field label={t("ownVan")}>
            {(props) => (
              <select {...props} value={vehicleId} onChange={(e) => setVehicleId(e.target.value)}>
                <option value="">{t("ownNone")}</option>
                {free.map((v) => (
                  <option key={v.id} value={v.id}>
                    {v.registrationNumber}, {v.title}
                  </option>
                ))}
              </select>
            )}
          </Field>
        </div>
        <Failure error={invite.error} own={errors} />
        <Button type="submit" className="self-start" disabled={invite.isPending}>
          {t("ownInvite")}
        </Button>
        <p className="text-muted">{t("ownInviteHelp")}</p>
      </form>
    </Panel>
  );
}
