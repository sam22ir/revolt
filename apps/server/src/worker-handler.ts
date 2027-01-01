import { withSentry } from "@sentry/cloudflare";
import { handle } from "./app.ts";
import type { Env } from "./env.ts";
import { productionDeps as deps } from "./production-deps.ts";
import { fcmSender } from "./push/fcm.ts";
import { sendEraPushes } from "./push/era-push.ts";
import { scheduled } from "./scheduled.ts";
import { sentryOptions } from "./sentry.ts";

/** Must match `triggers.crons` in wrangler.jsonc (left out there while the modern era is hidden). */
export const ERA_PUSH_CRON = "*/5 * * * *";

/** The deployed Worker's handler, wrapped by Sentry. Apart from `index.ts` (which also exports the Durable Objects), so tests can import it. */
export const worker = withSentry(sentryOptions, {
  fetch: (req: Request, env: Env, run: { readonly waitUntil: (work: Promise<unknown>) => void }): Promise<Response> => handle(req, env, deps, (work) => run.waitUntil(work)),
  scheduled: async (controller: { readonly scheduledTime: number; readonly cron?: string }, env: Env): Promise<void> => {
    // The every-5-minutes trigger only announces the era jump; the daily one does the cleanup.
    if (controller.cron === ERA_PUSH_CRON) await sendEraPushes(env, controller.scheduledTime, fcmSender(env));
    else await scheduled(controller.scheduledTime, env, deps);
  },
});
