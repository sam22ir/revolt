import type { TroopId } from "../troop-id.ts";
import type { Resources } from "../resources.ts";

export interface TroopDef {
  /** Only tier 1 exists in M3; tiers 2–5 come with research (GDD §4.3). */
  readonly tier: number;
  /** Cost to train one unit. */
  readonly cost: Resources;
  readonly trainSecPerUnit: number;
  readonly attack: number;
  readonly hp: number;
  /** Map tiles per minute. A march moves at its slowest unit's speed. */
  readonly speed: number;
  /** Resources one surviving unit carries home. */
  readonly carry: number;
  /** The type this one deals bonus damage to (the counter triangle), or null. */
  readonly counters: TroopId | null;
}

const c = (food: number, materiel: number, funds: number): Resources => ({ food, materiel, funds, support: 0 });

// Placeholder balance: round numbers, to be tuned. Infantry carry the loot themselves (no porters in this era).
// The modern era's counter triangle (docs/era-plan.md): snipers beat infantry, tanks beat snipers (armor), infantry beat
// tanks (anti-armor weapons). In the liberation era only infantry exist, so infantry's counter never fires there.
// Snipers and tanks carry little: the modern era's trucks are meant to carry (batch A, later).
// Equal strength for equal cost: attack × hp ÷ cost² is about the same for all three (battles go by numbers squared),
// so on an even budget the counter bonus decides (test/modern-troops.test.ts).
export const TROOPS: Readonly<Record<TroopId, TroopDef>> = {
  infantry: { tier: 1, cost: c(20, 10, 5), trainSecPerUnit: 6, attack: 10, hp: 30, speed: 2, carry: 20, counters: "tank" },
  sniper: { tier: 1, cost: c(30, 25, 15), trainSecPerUnit: 12, attack: 40, hp: 30, speed: 2, carry: 5, counters: "infantry" },
  tank: { tier: 1, cost: c(80, 120, 60), trainSecPerUnit: 40, attack: 110, hp: 150, speed: 1.5, carry: 10, counters: "sniper" },
};

/** Damage multiplier against the countered type. */
export const COUNTER_BONUS = 1.5;

/** Units one training batch may hold, per barracks level. */
export const TRAINING_BATCH_PER_LEVEL = 20;

/** Share of killed attackers that are lost; the rest come home wounded (GDD §4.3: mostly wounded). */
export const LOST_SHARE = 0.2;

export const MAX_BATTLE_ROUNDS = 4;

/** Wounded units one healing batch may hold, per infirmary level. */
export const HEAL_BATCH_PER_LEVEL = 15;
/** Healing a unit costs this share of training it (rounded up per resource), and takes this share of its training time. */
export const HEAL_COST_SHARE = 0.4;
export const HEAL_TIME_SHARE = 0.5;
