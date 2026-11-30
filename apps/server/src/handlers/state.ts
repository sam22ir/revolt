import { eraTimeline } from "@revolt/rules";
import { serverOpenedAt } from "../db/servers.ts";
import { json } from "../http.ts";
import { accountView, authenticate, currentBase, type Ctx } from "./context.ts";
import { syncSnapshot } from "./live-support.ts";

/** GET /v1/state — the base as the server computes it at its own `now`, and where the account's server stands in its eras. */
export const getState = async (ctx: Ctx): Promise<Response> => {
  const { account } = await authenticate(ctx);
  const { state, world, raid, guide } = await currentBase(ctx, account);
  await syncSnapshot(ctx, account, state);
  const era = eraTimeline(await serverOpenedAt(ctx.env.DB, account.server), ctx.now);
  return json({ account: accountView(account), state, liberations: world.liberations, guide, era, raid: raid === null ? null : { warnAt: raid.warnAt, arriveAt: raid.arriveAt, force: raid.force }, now: ctx.now });
};
