import { languageNames, type MessageKey } from "@marketplace/localization";
import { isLanguage, LANGUAGES } from "@marketplace/shared-types";
import { cn } from "@marketplace/design-system";
import { useEffect } from "react";
import { useTranslation } from "react-i18next";
import { Link, NavLink, Outlet } from "react-router";
import { useConfig } from "./backend";
import { changeLanguage } from "./i18n";

/** A menu entry. Add it together with the page it opens, never before. */
export interface NavigationItem {
  to: string;
  label: MessageKey;
}

export function Shell({ appName, navigation }: { appName: MessageKey; navigation: NavigationItem[] }) {
  const { t, i18n } = useTranslation();
  const { data: config } = useConfig();
  const brand = config?.brandName;

  useEffect(() => {
    document.title = brand ? `${brand} · ${t(appName)}` : t(appName);
  }, [brand, t, appName]);

  return (
    <div className="flex min-h-dvh flex-col">
      <a href="#content" className="sr-only focus:not-sr-only focus:absolute focus:m-2 focus:rounded focus:bg-surface focus:p-3">
        {t("skipToContent")}
      </a>
      <header className="bg-navy text-white">
        <div className="mx-auto flex max-w-6xl flex-wrap items-center gap-x-6 gap-y-2 px-4 py-3">
          <Link to="/" className="flex min-h-11 items-center gap-3 text-lg font-semibold">
            {config?.logoUrl && <img src={config.logoUrl} alt="" className="h-8" />}
            {brand && <span data-testid="brand">{brand}</span>}
            <span className="font-normal text-white/80">{t(appName)}</span>
          </Link>
          <label className="ml-auto flex items-center gap-2">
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
        </div>
        <nav aria-label={t("navigation")} className="mx-auto max-w-6xl px-4">
          <ul className="flex gap-1 overflow-x-auto">
            {navigation.map(({ to, label }) => (
              <li key={to}>
                <NavLink
                  to={to}
                  end={to === "/"}
                  className={({ isActive }) =>
                    cn("flex min-h-11 items-center border-b-4 px-3 whitespace-nowrap", isActive ? "border-orange" : "border-transparent")
                  }
                >
                  {t(label)}
                </NavLink>
              </li>
            ))}
          </ul>
        </nav>
      </header>
      <main id="content" tabIndex={-1} className="mx-auto w-full max-w-6xl flex-1 px-4 py-8">
        <Outlet />
      </main>
    </div>
  );
}
