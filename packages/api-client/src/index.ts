import createClient, { type Client } from "openapi-fetch";
import type { components, paths } from "./schema";

export type { components, paths };
export type PublicConfig = components["schemas"]["PublicConfig"];
export type ApiClient = Client<paths>;

/** An error answer of the API. `code` is stable and can be translated; `requestId` helps support find the log. */
export class ApiError extends Error {
  readonly status: number;
  readonly code: string;
  readonly requestId: string | undefined;

  constructor(status: number, body: unknown) {
    const problem = (typeof body === "object" && body !== null ? body : {}) as Record<string, unknown>;
    super(typeof problem.detail === "string" ? problem.detail : `Request failed with status ${status}`);
    this.name = "ApiError";
    this.status = status;
    this.code = typeof problem.code === "string" ? problem.code : "UNKNOWN";
    this.requestId = typeof problem.requestId === "string" ? problem.requestId : undefined;
  }
}

/**
 * @param baseUrl address of the API, for example https://api.example.lk
 * @param send sends one request; it can add the login
 */
export function createApiClient(
  baseUrl: string,
  send: (request: Request) => Promise<Response> = (request) => globalThis.fetch(request),
): ApiClient {
  const client = createClient<paths>({ baseUrl, fetch: send });
  client.use({
    async onResponse({ response }) {
      if (!response.ok) {
        throw new ApiError(response.status, await response.json().catch(() => null));
      }
    },
  });
  return client;
}

/** Whether the backend can serve requests now. Never answered from a cache. */
export async function isBackendReady(baseUrl: string, signal?: AbortSignal): Promise<boolean> {
  const response = await fetch(`${baseUrl}/actuator/health/readiness`, { cache: "no-store", signal: signal ?? null });
  return response.ok;
}
