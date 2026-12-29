import { advance } from "./advance.ts";
import type { BaseState } from "./base-state.ts";
import type { BattleResult } from "./battle.ts";
import { GUIDE_LOOT, GUIDE_LOOT_IDS, GUIDE_RAID_REWARD, GUIDE_RECRUITS, type GuideLootId } from "./data/guide.ts";
import type { World } from "./liberation.ts";
import { guideRaid } from "./guide-raid.ts";
import { grantReward } from "./reward.ts";

/**
 * The guided opening for brand-new accounts (GDD 4.11, the first ~10 minutes). Three loot piles pay for the first builds
 * and recruits; then the player builds through the real queue, and each `guide_next` checks that the base meets the step.
 * The only grants are the loot piles, the recruits' last seconds of training (see `recruitsReady`) and the first raid's reward. Every number is the server's.
 */
export { GUIDE_LOOT, GUIDE_LOOT_IDS, type GuideLootId };

export const isGuideLootId = (v: unknown): v is GuideLootId => GUIDE_LOOT_IDS.some((id) => id === v);

/** Ordered steps after the loot. "loot" is first; "done" is the end (finished or skipped). */
export const GUIDE_STEPS = ["loot", "hq", "supplies", "barracks", "train", "wall", "raid"] as const;
export type GuideStep = (typeof GUIDE_STEPS)[number];
export type GuideStage = GuideStep | "done";

export const isGuideStep = (v: unknown): v is GuideStep => GUIDE_STEPS.some((id) => id === v);

/** Steps the client advances with `guide_next` (the loot step has its own intent). */
export const GUIDE_NEXT_STEPS = GUIDE_STEPS.filter((s) => s !== "loot");

/** The infantry at home plus the infantry in the running batch. */
const infantryComing = (s: BaseState): number => s.troops.infantry + (s.training?.troop === "infantry" ? s.training.count : 0);

/** The running infantry batch comes out at once: the recruits stand ready when the tower does, so the first raid never waits for a timer. */
const recruitsReady = (s: BaseState): BaseState =>
  s.training?.troop === "infantry" ? { ...s, troops: { ...s.troops, infantry: infantryComing(s) }, training: null } : s;

/**
 * What the base must have before its step can be passed. The player builds and trains through the real queue; the
 * guide only checks. The raid step has no check: it is the fight itself.
 */
const REQUIRED: Readonly<Partial<Record<GuideStep, (s: BaseState) => boolean>>> = {
  hq: (s) => s.levels.hq >= 1,
  supplies: (s) => s.levels.farm >= 1 && s.levels.armory >= 1,
  barracks: (s) => s.levels.barracks >= 1,
  // Recruits still in training count: the player builds the tower meanwhile instead of watching a timer.
  train: (s) => infantryComing(s) >= GUIDE_RECRUITS,
  wall: (s) => s.levels.watchtower >= 1,
};

export interface GuideState {
  readonly stage: GuideStage;
  readonly loot: readonly GuideLootId[];
}

export const START_GUIDE: GuideState = { stage: "loot", loot: [] };
/** What an account that predates the guide gets: nothing to replay. */
export const FINISHED_GUIDE: GuideState = { stage: "done", loot: [] };

export const GUIDE_BLOCK_REASONS = ["guide_done", "not_current", "already_collected", "unknown_loot", "unknown_step", "requirement_unmet"] as const;
export type GuideBlockReason = (typeof GUIDE_BLOCK_REASONS)[number];

export type GuideIntent =
  | { readonly type: "guide_loot"; readonly item: GuideLootId }
  | { readonly type: "guide_next"; readonly step: GuideStep }
  | { readonly type: "guide_skip" };

export type GuideChange =
  | { readonly ok: true; readonly base: BaseState; readonly guide: GuideState; /** The first raid, on the `raid` step only. `held`: the base kept some troops. */ readonly raid: { readonly held: boolean; readonly battle: BattleResult } | null }
  | { readonly ok: false; readonly reason: GuideBlockReason };

/** The stage after `step`, or "done" after the last one. */
export const nextStage = (step: GuideStep): GuideStage => {
  const i = GUIDE_STEPS.indexOf(step);
  return i + 1 < GUIDE_STEPS.length ? GUIDE_STEPS[i + 1]! : "done";
};

/** Whether the guide still runs for the account. */
export const guideActive = (g: GuideState): boolean => g.stage !== "done";

/**
 * Applies one guide intent. Pure: the caller saves the returned base and guide together, under the base's version
 * check, so a repeated request cannot grant a loot pile or a step twice. A successful change returns the base advanced to `now`.
 */
export const applyGuideIntent = (base: BaseState, guide: GuideState, intent: GuideIntent, now: number, world: World): GuideChange => {
  if (intent.type === "guide_skip") {
    if (!guideActive(guide)) return { ok: false, reason: "guide_done" };
    // Skipping pays the piles not yet collected, so a skipped account is not left without its first builds.
    const missing = GUIDE_LOOT_IDS.filter((id) => !guide.loot.includes(id));
    const paid = missing.reduce((b, id) => grantReward(b, GUIDE_LOOT[id], now, world), base);
    return { ok: true, base: paid, guide: { stage: "done", loot: [...guide.loot, ...missing] }, raid: null };
  }
  if (!guideActive(guide)) return { ok: false, reason: "guide_done" };

  if (intent.type === "guide_loot") {
    if (!isGuideLootId(intent.item)) return { ok: false, reason: "unknown_loot" };
    if (guide.stage !== "loot") return { ok: false, reason: "not_current" };
    if (guide.loot.includes(intent.item)) return { ok: false, reason: "already_collected" };
    const loot = [...guide.loot, intent.item];
    const nextBase = grantReward(base, GUIDE_LOOT[intent.item], now, world);
    const stage: GuideStage = GUIDE_LOOT_IDS.every((id) => loot.includes(id)) ? "hq" : "loot";
    return { ok: true, base: nextBase, guide: { stage, loot }, raid: null };
  }

  // guide_next: the step must be the current one, so a repeated or out-of-order request does nothing.
  if (!isGuideStep(intent.step) || intent.step === "loot") return { ok: false, reason: "unknown_step" };
  if (guide.stage !== intent.step) return { ok: false, reason: "not_current" };
  const s = advance(base, now, world);

  if (intent.step === "raid") {
    const fought = guideRaid(s);
    // The reward is granted whether or not the base held: a lost first raid still gives the camp its supplies (GDD 4.11).
    const rewarded = grantReward(fought.state, GUIDE_RAID_REWARD, now, world);
    return { ok: true, base: rewarded, guide: { stage: "done", loot: guide.loot }, raid: { held: fought.held, battle: fought.battle } };
  }
  const required = REQUIRED[intent.step];
  if (required !== undefined && !required(s)) return { ok: false, reason: "requirement_unmet" };
  return { ok: true, base: intent.step === "wall" ? recruitsReady(s) : s, guide: { stage: nextStage(intent.step), loot: guide.loot }, raid: null };
};

/** Parses a stored guide row. Null for anything that is not a guide state (the caller treats that as corrupt). */
export const parseGuideState = (stage: unknown, loot: unknown): GuideState | null => {
  if (stage !== "done" && !isGuideStep(stage)) return null;
  if (!Array.isArray(loot) || !loot.every(isGuideLootId)) return null;
  return { stage: stage as GuideStage, loot: [...new Set(loot as GuideLootId[])] };
};
