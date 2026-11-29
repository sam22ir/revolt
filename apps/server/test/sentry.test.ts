import { describe, expect, test } from "vitest";
import { worker } from "../src/worker-handler.ts";
import type { Env } from "../src/env.ts";
import { sentryOptions } from "../src/sentry.ts";

// The Worker must answer exactly as before when no SENTRY_DSN is set: Sentry is then a no-op.
// The Worker's ExecutionContext, typed here because the test tsconfig has no Workers types. The wrapped handler's type
// omits the ctx parameter, so the fetch is cast to the runtime signature.
const ctx = { waitUntil: (): void => undefined, passThroughOnException: (): void => undefined };
const fetchWorker = worker.fetch as unknown as (req: Request, env: Env, ctx: object) => Promise<Response>;
const env = { GOOGLE_CLIENT_IDS: "", ALLOWED_ORIGINS: "" } as unknown as Env;

describe("Sentry on the Worker", () => {
  test("the Worker still answers with no DSN set", async () => {
    const res = await fetchWorker(new Request("https://worker.test/v1/no-such-route"), env, ctx);
    expect(res.status).toBe(404);
    expect(await res.json()).toEqual({ error: "not_found" });
  });

  test("no DSN, or a blank one, means no destination", () => {
    expect(sentryOptions(env).dsn).toBeUndefined();
    expect(sentryOptions({ ...env, SENTRY_DSN: "   " }).dsn).toBeUndefined();
    expect(sentryOptions({ ...env, SENTRY_DSN: "" }).dsn).toBeUndefined();
  });

  test("a DSN is passed through and events are tagged service=server", () => {
    const dsn = "https://key@o1.ingest.de.sentry.io/2";
    const opts = sentryOptions({ ...env, SENTRY_DSN: ` ${dsn} ` });
    expect(opts.dsn).toBe(dsn);
    expect(opts.initialScope).toEqual({ tags: { service: "server" } });
  });
});
