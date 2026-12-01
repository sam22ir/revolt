import { advance, applyGuideIntent, type GuideIntent } from "@revolt/rules";
import type { Account } from "../db/accounts.ts";
import { loadBase, saveBaseWithGuide } from "../db/bases.ts";
import { loadWorld } from "../db/liberations.ts";
import { HttpError, json } from "../http.ts";
import type { Ctx } from "./context.ts";
import { syncSnapshot } from "./live-support.ts";

const ATTEMPTS = 2;

/**
 * The guided opening's intents (loot, next step, skip). The rules decide every grant; the base and the guide are saved
 * in one row under the base's version check, so a repeated request never pays a loot pile or a step twice.
 */
export const guideIntent = async (ctx: Ctx, account: Account, intent: GuideIntent): Promise<Response> => {
  const db = ctx.env.DB;
  const world = await loadWorld(db, account.server);
  for (let i = 0; i < ATTEMPTS; i++) {
    const stored = await loadBase(db, account.id);
    if (stored === null) throw new HttpError("not_found");
    const current = advance(stored.state, ctx.now, world);
    const r = applyGuideIntent(current, stored.guide, intent, ctx.now, world);
    if (!r.ok) return json({ ok: false, reason: r.reason, state: current, guide: stored.guide, liberations: world.liberations, now: ctx.now });
    if (await saveBaseWithGuide(db, account.id, r.base, r.guide, stored.version, ctx.now)) {
      await syncSnapshot(ctx, account, r.base);
      // `raid` is the first raid's battle on the raid step (null otherwise), so the client can show it.
      return json({ ok: true, state: r.base, guide: r.guide, raid: r.raid, liberations: world.liberations, now: ctx.now });
    }
  }
  throw new HttpError("conflict");
};
