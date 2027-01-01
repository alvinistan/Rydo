import type { components } from "@marketplace/api-client";
import { cn } from "@marketplace/design-system";
import { isLanguage } from "@marketplace/shared-types";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import { type ReactNode, useEffect } from "react";
import { useTranslation } from "react-i18next";
import { Link } from "react-router";
import { useDates } from "./dates";
import { Waiting } from "./private";
import { api, useSessionStatus } from "./session";

export type Alert = components["schemas"]["Notification"];
type Audience = components["schemas"]["NotificationAudience"];

/** Which notifications a website shows, and what each one opens. */
export interface Alerts {
  audience: Audience[];
  open: (alert: Alert) => string | undefined;
}

const NEW_EVERY = 60_000;

function useUnread({ audience }: Alerts) {
  const loggedIn = useSessionStatus() === "in";
  const { data } = useQuery({
    queryKey: ["alerts-unread", audience],
    queryFn: async () => (await api.GET("/api/v1/notifications/unread", { params: { query: { audience } } })).data,
    refetchInterval: NEW_EVERY,
    enabled: loggedIn,
  });
  return loggedIn ? (data?.count ?? 0) : 0;
}

export function Bell({ alerts }: { alerts: Alerts }) {
  const { t } = useTranslation();
  const unread = useUnread(alerts);
  return (
    <Link
      to="/alerts"
      aria-label={unread > 0 ? `${t("alertsTitle")}, ${t("alertsNew", { count: unread })}` : t("alertsTitle")}
      className="relative flex size-11 items-center justify-center rounded-lg"
    >
      <Icon>{paths.bell}</Icon>
      {unread > 0 && (
        <span aria-hidden className="absolute top-1 right-0 min-w-5 rounded-full bg-orange px-1 text-center text-xs leading-5 font-semibold text-navy">
          {unread > 99 ? "99+" : unread}
        </span>
      )}
    </Link>
  );
}

export function AlertsPage({ alerts }: { alerts: Alerts }) {
  const { t, i18n } = useTranslation();
  const queries = useQueryClient();
  const { audience, open } = alerts;
  const language = isLanguage(i18n.language) ? i18n.language : "en";
  const { data, error, refetch } = useQuery({
    queryKey: ["alerts", audience, language],
    queryFn: async () => (await api.GET("/api/v1/notifications", { params: { query: { audience, language } } })).data ?? [],
    refetchInterval: NEW_EVERY,
  });

  // What is on the screen counts as seen, but keeps its mark until the page is opened again.
  const newest = data?.find((alert) => !alert.read)?.createdAt;
  useEffect(() => {
    if (!newest) return;
    void api
      .POST("/api/v1/notifications/read", { body: { audiences: audience, until: newest } })
      .then(() => queries.invalidateQueries({ queryKey: ["alerts-unread"] }))
      // It stays new and is marked the next time.
      .catch(() => undefined);
  }, [newest, audience, queries]);

  if (!data) return <Waiting error={error} retry={refetch} />;
  return (
    <div className="mx-auto flex max-w-2xl flex-col gap-5">
      <h1 className="text-2xl font-semibold">{t("alertsTitle")}</h1>
      {data.length === 0 ? (
        <p className="text-muted">{t("alertsNone")}</p>
      ) : (
        <ul className="overflow-hidden rounded-2xl border border-line bg-surface">
          {data.map((alert) => (
            <li key={alert.id} className="border-b border-line last:border-0">
              <Row alert={alert} to={open(alert)} />
            </li>
          ))}
        </ul>
      )}
    </div>
  );
}

function Row({ alert, to }: { alert: Alert; to: string | undefined }) {
  const { t } = useTranslation();
  const ago = useAgo();
  const { path, colour } = look(alert.code);
  const content = (
    <>
      <span className={cn("flex size-10 shrink-0 items-center justify-center rounded-full", colour)}>
        <Icon>{path}</Icon>
      </span>
      <span className="flex min-w-0 flex-1 flex-col gap-1">
        <span className="flex items-start justify-between gap-3">
          <span className="font-semibold">{alert.title}</span>
          <time dateTime={alert.createdAt} className="shrink-0 text-sm text-muted">
            {ago(alert.createdAt)}
          </time>
        </span>
        <span className="break-words text-muted">{alert.text}</span>
      </span>
      {!alert.read && (
        <span className="mt-2 size-2.5 shrink-0 rounded-full bg-blue">
          <span className="sr-only">{t("alertsUnread")}</span>
        </span>
      )}
    </>
  );
  const shape = cn("flex items-start gap-3 p-4", !alert.read && "bg-blue/5");
  return to ? (
    <Link to={to} className={cn(shape, "hover:bg-canvas")}>
      {content}
    </Link>
  ) : (
    <div className={shape}>{content}</div>
  );
}

function useAgo() {
  const { t } = useTranslation();
  const { dayTime } = useDates();
  return (instant: string) => {
    const minutes = Math.floor((Date.now() - Date.parse(instant)) / 60_000);
    if (minutes < 1) return t("alertsNow");
    if (minutes < 60) return t("alertsMinutes", { count: minutes });
    return minutes < 24 * 60 ? t("alertsHours", { count: Math.floor(minutes / 60) }) : dayTime(instant);
  };
}

const paths = {
  bell: <path d="M18 8a6 6 0 0 0-12 0c0 7-3 9-3 9h18s-3-2-3-9M13.7 21a2 2 0 0 1-3.4 0" />,
  check: <path d="m5 12 5 5L20 7" />,
  clock: <path d="M12 7v5l3 2M21 12a9 9 0 1 1-18 0 9 9 0 0 1 18 0" />,
  money: <path d="M3 6h18v12H3zM3 10h18M7 15h3" />,
  swap: <path d="M7 4 3 8l4 4M3 8h14M17 12l4 4-4 4M21 16H7" />,
  stop: <path d="M12 8v5M12 16.5v.01M21 12a9 9 0 1 1-18 0 9 9 0 0 1 18 0" />,
};

const kinds: [RegExp, keyof typeof paths, string][] = [
  [/^CASH_(TAKEN|CORRECTED)$/, "money", "bg-green/10 text-green-text"],
  [/CANCELLED|GIVEN_UP|MISSED|REFUSED|REJECTED|SUSPENDED|MORE_INFO|ENDING|TAKEN$/, "stop", "bg-orange/15 text-orange-text"],
  [/^MOVED|CHANGED|JOINED/, "swap", "bg-orange/15 text-orange-text"],
  [/CHARGE|OFFER|PRICE|REFUND|PAYOUT|BANK/, "money", "bg-green/10 text-green-text"],
  [/BOOKED|HIRED|SOLD|APPROVED|RESTORED|ARRIVED/, "check", "bg-green/10 text-green-text"],
  [/REMINDER|STARTED|LEFT/, "clock", "bg-blue/10 text-blue"],
];

/** A code that this version does not know yet still gets a bell. */
export function look(code: string): { path: ReactNode; colour: string } {
  const [, icon, colour] = kinds.find(([codes]) => codes.test(code)) ?? [undefined, "bell" as const, "bg-blue/10 text-blue"];
  return { path: paths[icon], colour };
}

function Icon({ children }: { children: ReactNode }) {
  return (
    <svg aria-hidden viewBox="0 0 24 24" className="size-5" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round">
      {children}
    </svg>
  );
}
