import { advance } from "./advance.ts";
import type { BaseState } from "./base-state.ts";
import type { World } from "./liberation.ts";
import { grantReward, type Reward } from "./reward.ts";
import { addTroops, ZERO_TROOPS, type Troops } from "./troops.ts";

/**
 * The guided opening for brand-new accounts (the first ~5 minutes). Steps run in order and are recorded per account.
 * Builds inside the guide are instant and free: they set a level directly instead of starting a queued job. The
 * guide never adds a building type; the housing and the wall are visual steps only.
 */

/** Pieces of loot scattered around the starting house. Each one is collected once. */
export const GUIDE_LOOT_IDS = ["trees", "stones", "dirt", "water_can"] as const;
export type GuideLootId = (typeof GUIDE_LOOT_IDS)[number];

export const isGuideLootId = (v: unknown): v is GuideLootId => GUIDE_LOOT_IDS.some((id) => id === v);

/** What each loot pile hands out. Small on purpose: enough to start, not enough to skip the economy. */
export const GUIDE_LOOT: Readonly<Record<GuideLootId, Reward>> = {
  trees: { resources: { materiel: 150 } },
  stones: { resources: { funds: 150 } },
  dirt: { resources: { food: 150 } },
  water_can: { resources: { water: 120 } },
};

/** Ordered steps after the loot. "loot" is first; "done" is the end (finished or skipped). */
export const GUIDE_STEPS = ["loot", "hq", "housing", "supplies", "wall", "garrison", "raid"] as const;
export type GuideStep = (typeof GUIDE_STEPS)[number];
export type GuideStage = GuideStep | "done";

export const isGuideStep = (v: unknown): v is GuideStep => GUIDE_STEPS.some((id) => id === v);

/** Steps the client advances with `guide_next` (the loot step has its own intent). */
export const GUIDE_NEXT_STEPS = GUIDE_STEPS.filter((s) => s !== "loot");

/** Level the farm, the armory (supplies) and the barracks (garrison) reach in the guide. */
export const GUIDE_LEVEL = 2;
/** Water the supplies step adds: the first era has no well, so the water source is a cistern grant. */
export const GUIDE_SUPPLY_WATER = 200;
/** Infantry the garrison step gives at once (the barracks trains them instantly in the guide). */
export const GUIDE_RECRUITS = 10;
/** Reward for beating the Ash Legion raid. Granted once, on the `raid` step. */
export const GUIDE_RAID_REWARD: Reward = { resources: { food: 100, materiel: 100, funds: 100 } };

export interface GuideState {
  readonly stage: GuideStage;
  readonly loot: readonly GuideLootId[];
}

export const START_GUIDE: GuideState = { stage: "loot", loot: [] };
/** What an account that predates the guide gets: nothing to replay. */
export const FINISHED_GUIDE: GuideState = { stage: "done", loot: [] };

export const GUIDE_BLOCK_REASONS = ["guide_done", "not_current", "already_collected", "unknown_loot", "unknown_step"] as const;
export type GuideBlockReason = (typeof GUIDE_BLOCK_REASONS)[number];

export type GuideIntent =
  | { readonly type: "guide_loot"; readonly item: GuideLootId }
  | { readonly type: "guide_next"; readonly step: GuideStep }
  | { readonly type: "guide_skip" };

export type GuideChange =
  | { readonly ok: true; readonly base: BaseState; readonly guide: GuideState }
  | { readonly ok: false; readonly reason: GuideBlockReason };

/** The stage after `step`, or "done" after the last one. */
export const nextStage = (step: GuideStep): GuideStage => {
  const i = GUIDE_STEPS.indexOf(step);
  return i + 1 < GUIDE_STEPS.length ? GUIDE_STEPS[i + 1]! : "done";
};

/** Whether the guide still runs for the account. */
export const guideActive = (g: GuideState): boolean => g.stage !== "done";

/** The base effect a step has when the player completes it. Housing, the wall and the HQ are visual: no effect. */
const applyStepEffect = (base: BaseState, step: GuideStep, now: number, world: World): BaseState => {
  const s = advance(base, now, world);
  switch (step) {
    case "supplies": {
      const levels = { ...s.levels, farm: Math.max(s.levels.farm, GUIDE_LEVEL), armory: Math.max(s.levels.armory, GUIDE_LEVEL) };
      return grantReward({ ...s, levels }, { resources: { water: GUIDE_SUPPLY_WATER } }, now, world);
    }
    case "garrison": {
      const levels = { ...s.levels, barracks: Math.max(s.levels.barracks, GUIDE_LEVEL) };
      const troops: Troops = addTroops(s.troops, { ...ZERO_TROOPS, infantry: GUIDE_RECRUITS });
      return { ...s, levels, troops };
    }
    case "raid":
      return grantReward(s, GUIDE_RAID_REWARD, now, world);
    case "loot":
    case "hq":
    case "housing":
    case "wall":
      return s;
  }
};

/**
 * Applies one guide intent. Pure: the caller saves the returned base and guide together, under the base's version
 * check, so a repeated request cannot grant a loot pile or a step twice.
 */
export const applyGuideIntent = (base: BaseState, guide: GuideState, intent: GuideIntent, now: number, world: World): GuideChange => {
  if (intent.type === "guide_skip") {
    if (!guideActive(guide)) return { ok: false, reason: "guide_done" };
    return { ok: true, base, guide: { stage: "done", loot: guide.loot } };
  }
  if (!guideActive(guide)) return { ok: false, reason: "guide_done" };

  if (intent.type === "guide_loot") {
    if (!isGuideLootId(intent.item)) return { ok: false, reason: "unknown_loot" };
    if (guide.stage !== "loot") return { ok: false, reason: "not_current" };
    if (guide.loot.includes(intent.item)) return { ok: false, reason: "already_collected" };
    const loot = [...guide.loot, intent.item];
    const nextBase = grantReward(base, GUIDE_LOOT[intent.item], now, world);
    const stage: GuideStage = GUIDE_LOOT_IDS.every((id) => loot.includes(id)) ? "hq" : "loot";
    return { ok: true, base: nextBase, guide: { stage, loot } };
  }

  // guide_next: the step must be the current one, so a repeated or out-of-order request does nothing.
  if (!isGuideStep(intent.step) || intent.step === "loot") return { ok: false, reason: "unknown_step" };
  if (guide.stage !== intent.step) return { ok: false, reason: "not_current" };
  return {
    ok: true,
    base: applyStepEffect(base, intent.step, now, world),
    guide: { stage: nextStage(intent.step), loot: guide.loot },
  };
};

/** Parses a stored guide row. Null for anything that is not a guide state (the caller treats that as corrupt). */
export const parseGuideState = (stage: unknown, loot: unknown): GuideState | null => {
  if (stage !== "done" && !isGuideStep(stage)) return null;
  if (!Array.isArray(loot) || !loot.every(isGuideLootId)) return null;
  return { stage: stage as GuideStage, loot: [...new Set(loot as GuideLootId[])] };
};
