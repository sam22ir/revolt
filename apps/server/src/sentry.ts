import * as Sentry from "@sentry/cloudflare";
import type { Env } from "./env.ts";
import type { CrashReporter, Props } from "./telemetry.ts";

/**
 * Sentry for the Worker (errors only, no performance traces). Events carry `service=server`, so they can be told apart
 * from `service=client` in the one shared project. With no `SENTRY_DSN` the SDK has no destination and sends nothing.
 * Never attach account ids, handles or receipts here.
 */
export const sentryOptions = (env: Env): Sentry.CloudflareOptions => ({
  dsn: env.SENTRY_DSN === undefined || env.SENTRY_DSN.trim() === "" ? undefined : env.SENTRY_DSN.trim(),
  tracesSampleRate: 0,
  initialScope: { tags: { service: "server" } },
});

/** Reports errors the app catches and answers with a 500 (they never reach withSentry's own capture). */
export const sentryCrashReporter: CrashReporter = {
  capture: (error: unknown, context?: Props): void => {
    Sentry.captureException(error, { extra: { ...context } });
  },
};
