import { cn, Panel } from "@marketplace/design-system";
import type { MessageKey } from "@marketplace/localization";
import { useState } from "react";
import { useTranslation } from "react-i18next";
import { Link } from "react-router";
import { useCarSharingOpen } from "./rides/use-rides";
import { SearchForm } from "./search-form";

const services = ["goSeats", "goVan", "goCar"] as const satisfies MessageKey[];
const promises = [
  ["goChecked", "goCheckedHelp"],
  ["goPriceStays", "goPriceStaysHelp"],
] as const satisfies [MessageKey, MessageKey][];

export function HomePage() {
  const { t } = useTranslation();
  const carsOpen = useCarSharingOpen().data ?? false;
  const [service, setService] = useState<(typeof services)[number]>("goSeats");
  return (
    <div className="flex flex-col gap-8">
      <section className="-mx-4 -mt-8 flex flex-col gap-6 bg-navy px-4 py-10 text-white sm:mx-0 sm:mt-0 sm:rounded-2xl sm:px-8">
        <div className="flex flex-col gap-3">
          <h1 className="text-3xl font-bold text-balance sm:text-5xl">{t("goTitle")}</h1>
          <p className="max-w-xl text-lg text-white/80">{t("goIntro")}</p>
        </div>
        <div role="group" aria-label={t("goHeading")} className="flex flex-wrap gap-2">
          {services.map((key) => (
            <button
              key={key}
              type="button"
              aria-pressed={service === key}
              onClick={() => setService(key)}
              className={cn("min-h-12 flex-[1_1_8rem] cursor-pointer rounded-xl px-4 font-semibold sm:flex-none", service === key ? "bg-surface text-navy" : "bg-white/15 text-white")}
            >
              {t(key)}
            </button>
          ))}
        </div>
        {service === "goSeats" ? (
          <SearchForm />
        ) : service === "goVan" ? (
          <SearchForm key="van" page="/full-van" />
        ) : service === "goCar" && carsOpen ? (
          <div className="flex flex-col gap-3">
            <SearchForm key="cars" page="/cars" />
            <Link to="/share-your-car" className="inline-flex min-h-11 items-center self-start font-semibold text-white underline">
              {t("shareCar")}
            </Link>
          </div>
        ) : (
          <div role="status" className="rounded-2xl bg-surface p-5 text-navy">
            <p className="font-semibold">{t("goSoon", { service: t("goCar") })}</p>
            <p className="text-muted">{t("goSoonHelp")}</p>
            <Link to="/share-your-car" className="mt-3 inline-flex min-h-11 items-center font-semibold text-primary underline">
              {t("shareCar")}
            </Link>
          </div>
        )}
      </section>
      <div className="grid gap-4 sm:grid-cols-2">
        {promises.map(([title, help]) => (
          <Panel key={title} title={t(title)}>
            <p className="text-muted">{t(help)}</p>
          </Panel>
        ))}
      </div>
    </div>
  );
}
