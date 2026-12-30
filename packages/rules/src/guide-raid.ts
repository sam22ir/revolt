import type { BaseState } from "./base-state.ts";
import { NO_BATTLE_MODIFIER, resolveBattle, type BattleResult } from "./battle.ts";
import { lessonBonus } from "./effects.ts";
import { WATCHTOWER_DEFENSE_PER_LEVEL } from "./data/raids.ts";
import { GUIDE_RAID_FORCE, GUIDE_RAID_SEED } from "./data/guide.ts";
import { LOST_SHARE } from "./data/troops.ts";
import { ZERO_RESOURCES } from "./resources.ts";
import { addTroops, mapTroops, subtractTroops, totalTroops } from "./troops.ts";

/** How much less damage the home troops take from the raid: the watchtower's defence (levels 0 and 1 have none) and the alliance's lookouts. */
export const watchtowerDefence = (s: Pick<BaseState, "levels" | "perks"> & Partial<Pick<BaseState, "lessons">>): number =>
  1 / (1 + WATCHTOWER_DEFENSE_PER_LEVEL * Math.max(0, s.levels.watchtower - 1) + lessonBonus({ lessons: s.lessons ?? [], perks: s.perks }, "defence"));

export interface GuideRaid {
  /** The base holds when some home troops are still standing. The battle's `victory` is the raiders' (the patrol's). */
  readonly held: boolean;
  readonly battle: BattleResult;
  /** The base after the fight: the home troops it lost are gone, the wounded come home. Loot is not part of the raid. */
  readonly state: BaseState;
}

/**
 * The first colonial raid of the opening (GDD 4.11): the fixed force against the home troops, with the watchtower's defence,
 * fixed seed. Pure: the same base always gives the same result. Losses follow the raid rules (LOST_SHARE of the killed is gone,
 * the rest is wounded).
 */
export const guideRaid = (s: BaseState, seed: number = GUIDE_RAID_SEED): GuideRaid => {
  const battle = resolveBattle(GUIDE_RAID_FORCE, s.troops, ZERO_RESOURCES, seed, NO_BATTLE_MODIFIER, watchtowerDefence(s));
  const killed = battle.defenderKilled;
  const lost = mapTroops((id) => Math.floor(killed[id] * LOST_SHARE));
  const wounded = subtractTroops(killed, lost);
  const troops = subtractTroops(s.troops, killed);
  return { held: totalTroops(troops) > 0, battle, state: { ...s, troops, wounded: addTroops(s.wounded, wounded) } };
};
