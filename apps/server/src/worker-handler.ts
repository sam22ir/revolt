import { withSentry } from "@sentry/cloudflare";
import { handle } from "./app.ts";
import type { Env } from "./env.ts";
import { productionDeps as deps } from "./production-deps.ts";
import { scheduled } from "./scheduled.ts";
import { sentryOptions } from "./sentry.ts";

/** The deployed Worker's handler, wrapped by Sentry. Apart from `index.ts` (which also exports the Durable Objects), so tests can import it. */
export const worker = withSentry(sentryOptions, {
  fetch: (req: Request, env: Env): Promise<Response> => handle(req, env, deps),
  scheduled: (controller: { readonly scheduledTime: number }, env: Env): Promise<void> => scheduled(controller.scheduledTime, env, deps),
});
