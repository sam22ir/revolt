import { giftsView, missionDay, missionDayStart, taleWaiting } from "@revolt/rules";
import { serverTimeline } from "../era.ts";
import { json } from "../http.ts";
import { accountView, authenticate, currentBase, type Ctx } from "./context.ts";
import { backgroundOf, syncSnapshot } from "./live-support.ts";

/** GET /v1/state — the base as the server computes it at its own `now`, and where the account's server stands in its eras. */
export const getState = async (ctx: Ctx): Promise<Response> => {
  const { account } = await authenticate(ctx);
  const { state, world, raid, sweep, sweepNotice, guide } = await currentBase(ctx, account);
  ctx.later("snapshot", () => syncSnapshot(ctx, account, state));
  // One of the camp's people may have something to ask today, once the opening is over.
  const day = missionDay(ctx.now, backgroundOf(account));
  const waiting = guide.stage === "done" ? taleWaiting(state, account.id, day) : null;
  const tale = waiting === null ? null : { id: waiting, day };
  const era = await serverTimeline(ctx.env, account.server, ctx.now);
  return json({ account: accountView(account), state, liberations: world.liberations, guide, era, raid: raid === null ? null : { warnAt: raid.warnAt, arriveAt: raid.arriveAt, force: raid.force }, sweep, sweepNotice, tale, gifts: { ...giftsView(state, day), day, nextDayAt: missionDayStart(day + 1, backgroundOf(account)) }, now: ctx.now });
};
