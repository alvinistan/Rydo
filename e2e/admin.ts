import { execFileSync } from "node:child_process";
import { createHmac } from "node:crypto";

/** Only for tests. Login, which will hand out tokens, does not exist yet. */
export const TOKEN_SECRET = "end-to-end-test-secret-32-characters";
const ADMIN_ID = "00000000-0000-4000-8000-0000000000ad";

function query(sql: string) {
  const url = new URL((process.env.DATABASE_URL ?? "jdbc:postgresql://localhost:5432/marketplace").replace(/^jdbc:/, ""));
  url.username = process.env.DATABASE_USER ?? "marketplace";
  url.password = process.env.DATABASE_PASSWORD ?? "marketplace";
  execFileSync("psql", [url.href, "-qv", "ON_ERROR_STOP=1", "-c", sql]);
}

/** The header of a request by a test admin, whose account is made if needed. */
export function adminHeaders() {
  query(`INSERT INTO users (id, email) VALUES ('${ADMIN_ID}', 'e2e-admin@example.test') ON CONFLICT DO NOTHING`);
  const encode = (part: object) => Buffer.from(JSON.stringify(part)).toString("base64url");
  const claims = { sub: ADMIN_ID, iss: "marketplace", roles: ["ADMIN"], exp: Math.floor(Date.now() / 1000) + 600 };
  const content = `${encode({ alg: "HS256", typ: "JWT" })}.${encode(claims)}`;
  return { Authorization: `Bearer ${content}.${createHmac("sha256", TOKEN_SECRET).update(content).digest("base64url")}` };
}
