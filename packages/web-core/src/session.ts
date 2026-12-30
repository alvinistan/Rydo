import { ApiError, type components, createApiClient } from "@marketplace/api-client";
import { useSyncExternalStore } from "react";

export type LoginResult = components["schemas"]["LoginResult"];
export type AppId = "PASSENGER_WEB" | "OWNER_WEB" | "ADMIN_WEB";
type SessionStatus = "checking" | "in" | "out";

/** Set at build time. Without it, the API is expected at the app's own address. */
export const baseUrl: string = import.meta.env.VITE_API_BASE_URL || window.location.origin;

/** Kept in memory only. The refresh token is in a cookie that scripts cannot read. */
let accessToken: string | undefined;
let status: SessionStatus = "checking";
let app: AppId = "PASSENGER_WEB";
let refreshing: Promise<boolean> | undefined;
const listeners = new Set<() => void>();

function set(token: string | undefined) {
  accessToken = token;
  status = token ? "in" : "out";
  for (const listener of listeners) listener();
}

export const api = createApiClient(baseUrl, async (request) => {
  if (new URL(request.url).pathname.startsWith("/api/v1/auth/")) {
    return globalThis.fetch(new Request(request, { credentials: "include" }));
  }
  if (!accessToken) return globalThis.fetch(request);
  const again = request.clone();
  const response = await globalThis.fetch(withToken(request));
  // Access tokens last a quarter of an hour. Get a new one and send the request once more.
  return response.status === 401 && (await refresh()) ? globalThis.fetch(withToken(again)) : response;
});

function withToken(request: Request) {
  request.headers.set("Authorization", `Bearer ${accessToken}`);
  return request;
}

const header = () => ({ header: { "X-App": app } });

/** Several requests may find the token too old at once. They share one refresh. */
function refresh(): Promise<boolean> {
  refreshing ??= api
    .POST("/api/v1/auth/refresh", { params: header() })
    .then(({ data }) => {
      set(data?.accessToken);
      return true;
    })
    .catch((error: unknown) => {
      // Without a connection nobody is logged out.
      if (error instanceof ApiError || status === "checking") set(undefined);
      return false;
    })
    .finally(() => {
      refreshing = undefined;
    });
  return refreshing;
}

/** Takes up the session of an earlier visit, if there is one. */
export function startSession(id: AppId): Promise<boolean> {
  app = id;
  accessToken = undefined;
  status = "checking";
  return refresh();
}

export const requestCode = async (phone: string, locale: "en" | "ta" | "si") =>
  (await api.POST("/api/v1/auth/otp/request", { body: { phone, locale } })).data;

export async function loginWithCode(phone: string, code: string, locale: "en" | "ta" | "si") {
  const { data } = await api.POST("/api/v1/auth/otp/verify", { params: header(), body: { phone, code, locale } });
  set(data?.accessToken);
}

/** Staff send email and password first, and then again with the code. */
export async function loginStaff(body: components["schemas"]["StaffLoginRequest"]): Promise<LoginResult | undefined> {
  const { data } = await api.POST("/api/v1/auth/login", { params: header(), body });
  if (data?.accessToken) set(data.accessToken);
  return data;
}

export async function logout() {
  await api.POST("/api/v1/auth/logout", { params: header() });
  set(undefined);
}

function subscribe(listener: () => void) {
  listeners.add(listener);
  return () => void listeners.delete(listener);
}

export const useSessionStatus = () => useSyncExternalStore(subscribe, () => status);
