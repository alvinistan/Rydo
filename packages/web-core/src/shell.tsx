import { languageNames, type MessageKey } from "@marketplace/localization";
import { isLanguage, LANGUAGES } from "@marketplace/shared-types";
import { cn, MessagePage } from "@marketplace/design-system";
import { type Query, useQueryClient } from "@tanstack/react-query";
import { type ReactElement, useEffect, useRef } from "react";
import { useTranslation } from "react-i18next";
import { Link, NavLink, Outlet } from "react-router";
import { type Alerts, Bell } from "./alerts";
import { useConfig } from "./backend";
import { changeLanguage } from "./i18n";
import { useSessionStatus } from "./session";

/** A menu entry. Add it together with the page it opens, never before. */
export interface NavigationItem {
  to: string;
  label: MessageKey;
}

/** First parts of the query keys that hold nothing personal. */
const openData = new Set<unknown>(["config", "backend-status"]);

interface ShellProps {
  appName: MessageKey;
  layout: "top" | "side";
  navigation: NavigationItem[];
  gate: ReactElement | undefined;
  alerts: Alerts | undefined;
  above: ReactElement | undefined;
}

export function Shell({ appName, layout, navigation, gate, alerts, above }: ShellProps) {
  const { t } = useTranslation();
  const { data: config } = useConfig();
  const brand = config?.brandName;
  const side = layout === "side";
  const session = useSessionStatus();
  const queries = useQueryClient();
  const closed = gate !== undefined && session !== "in";

  const before = useRef(session);

  useEffect(() => {
    // The next person at this computer must not see what was loaded before. A visitor who never logged in has loaded nothing personal.
    if (session === "out" && before.current === "in") {
      const predicate = ({ queryKey }: Query) => !openData.has(queryKey[0]);
      queries.removeQueries({ predicate, type: "inactive" });
      // A page that stays open has to load again. Removing its data would leave it waiting for ever.
      void queries.resetQueries({ predicate, type: "active" });
    }
    before.current = session;
  }, [session, queries]);

  useEffect(() => {
    document.title = brand ? `${brand} · ${t(appName)}` : t(appName);
  }, [brand, t, appName]);

  return (
    <div className={cn("flex min-h-dvh flex-col", side && "lg:flex-row")}>
      <a href="#content" className="sr-only focus:not-sr-only focus:absolute focus:m-2 focus:rounded focus:bg-surface focus:p-3">
        {t("skipToContent")}
      </a>
      <header className={cn("bg-navy text-white", side && "lg:w-60 lg:shrink-0 lg:px-3 lg:py-5")}>
        <div
          className={cn(
            "flex flex-wrap items-center gap-x-6 gap-y-2 px-4 py-3",
            side ? "lg:flex-col lg:items-stretch lg:px-3 lg:py-0" : "mx-auto max-w-6xl",
          )}
        >
          <Link to="/" className={cn("flex min-h-11 items-center gap-3 text-lg font-semibold", side && "lg:flex-wrap lg:gap-y-0")}>
            {config?.logoUrl && <img src={config.logoUrl} alt="" className="h-10" />}
            {brand && (
              <span data-testid="brand" className={config.logoUrl ? "sr-only" : undefined}>
                {brand}
              </span>
            )}
            <span className="font-normal text-white/80">{t(appName)}</span>
          </Link>
          <LanguageMenu className={side ? "ml-auto lg:ml-0" : "ml-auto"} />
          {alerts && session === "in" && <Bell alerts={alerts} />}
          {session !== "checking" && !closed && (
            <Link to={session === "in" ? "/account" : "/login"} className="flex min-h-11 items-center underline">
              {t(session === "in" ? "account" : "signInOrRegister")}
            </Link>
          )}
        </div>
        {!closed && (
          <nav aria-label={t("navigation")} className={side ? "px-4 lg:mt-4 lg:px-0" : "mx-auto max-w-6xl px-4"}>
            <ul className={cn("flex gap-1 overflow-x-auto", side && "lg:flex-col")}>
              {navigation.map(({ to, label }) => (
                <li key={to}>
                  <NavLink
                    to={to}
                    end={to === "/"}
                    className={({ isActive }) =>
                      cn(
                        "flex min-h-11 items-center border-b-4 px-3 whitespace-nowrap",
                        isActive ? "border-orange" : "border-transparent",
                        side && "lg:rounded-lg lg:border-0 lg:whitespace-normal",
                        side && isActive && "lg:bg-surface lg:font-semibold lg:text-navy",
                      )
                    }
                  >
                    {t(label)}
                  </NavLink>
                </li>
              ))}
            </ul>
          </nav>
        )}
      </header>
      <main id="content" tabIndex={-1} className={cn("w-full min-w-0 flex-1 px-4 py-8", side ? "lg:px-7" : "mx-auto max-w-6xl")}>
        {session === "in" && above}
        {!closed ? <Outlet /> : session === "checking" ? <MessagePage title={t("loading")} /> : gate}
      </main>
    </div>
  );
}

function LanguageMenu({ className }: { className: string }) {
  const { t, i18n } = useTranslation();
  return (
    <label className={cn("flex items-center gap-2", className)}>
      <span className="sr-only">{t("language")}</span>
      <select
        value={i18n.language}
        onChange={(event) => isLanguage(event.target.value) && void changeLanguage(event.target.value)}
        className="min-h-11 rounded-lg border border-white/40 bg-navy px-3"
      >
        {LANGUAGES.map((language) => (
          <option key={language} value={language} lang={language}>
            {languageNames[language]}
          </option>
        ))}
      </select>
    </label>
  );
}
