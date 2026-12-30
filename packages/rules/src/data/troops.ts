import type { TroopId } from "../troop-id.ts";
import type { Resources } from "../resources.ts";

export interface TroopDef {
  /** The barracks level that teaches it. */
  readonly tier: number;
  /** Cost to train one unit. */
  readonly cost: Resources;
  readonly trainSecPerUnit: number;
  readonly attack: number;
  readonly hp: number;
  /** Map tiles per minute (about 11 times the first draft: a 10-tile trip takes about 30 s). A march moves at its slowest unit's speed. */
  readonly speed: number;
  /** Resources one surviving unit carries home. */
  readonly carry: number;
  /** Fuel burnt when one unit leaves on a march (vehicles only; the fuel is spent at departure and not given back). */
  readonly fuelPerMarch: number;
  /** The type this one deals bonus damage to (the counter triangle), or null. */
  readonly counters: TroopId | null;
}

const c = (food: number, materiel: number, funds: number): Resources => ({ food, materiel, funds, support: 0, water: 0, fuel: 0 });

// Balanced with packages/rules/tools/battle-sim.ts: at equal resource cost the triangle holds and no type dominates.
// Infantry is the colonial-era anchor and stays as it was; sniper and tank are tuned to match its attack x hp per cost squared. Infantry carry the loot themselves (no porters in this era).
export const TROOPS: Readonly<Record<TroopId, TroopDef>> = {
  // The counter triangle (era plan): snipers beat infantry, tanks beat snipers, infantry beat tanks.
  infantry: { tier: 1, cost: c(20, 10, 5), trainSecPerUnit: 6, attack: 10, hp: 30, speed: 22, carry: 20, fuelPerMarch: 0, counters: "tank" },
  // Scouts know the paths: fast and cheap, light in a stand-up fight. Saboteurs are slow to teach and hit hardest. What each is good against
  // is how the enemy stands (KIND_AGAINST in data/tactics.ts), so a mixed camp always has the right people.
  scout: { tier: 3, cost: c(22, 6, 6), trainSecPerUnit: 6, attack: 10, hp: 27, speed: 34, carry: 14, fuelPerMarch: 0, counters: null },
  saboteur: { tier: 6, cost: c(20, 14, 8), trainSecPerUnit: 8, attack: 14, hp: 28, speed: 20, carry: 16, fuelPerMarch: 0, counters: null },
  // Modern era. Snipers hit hard from cover but are fragile; tanks are slow to build, tough and carry nothing (trucks will carry).
  sniper: { tier: 1, cost: { ...c(16, 12, 12), water: 8 }, trainSecPerUnit: 7, attack: 24, hp: 25, speed: 22, carry: 10, fuelPerMarch: 0, counters: "infantry" },
  // External transport truck (logistics): no attack, carries a lot, costs fuel. It rides with a march and takes hits like the rest.
  truck: { tier: 1, cost: { ...c(30, 60, 20), fuel: 15 }, trainSecPerUnit: 20, attack: 0, hp: 40, speed: 33, carry: 100, fuelPerMarch: 1, counters: null },
  tank: { tier: 1, cost: { ...c(25, 45, 25), fuel: 22 }, trainSecPerUnit: 18, attack: 30, hp: 120, speed: 33, carry: 0, fuelPerMarch: 2, counters: "sniper" },
};

/**
 * Internal trucks (era plan): a truck at home hauls production from the farm, wells and depots to the stores, so each one raises
 * the base's hourly output by this share, up to INTERNAL_TRUCK_CAP trucks (+20%). A truck on a march is an external truck and
 * does not count. Popular support is not hauled, so it is not raised.
 */
export const INTERNAL_TRUCK_BONUS = 0.02;
export const INTERNAL_TRUCK_CAP = 10;

/** Damage multiplier against the countered type (see the triangle above). */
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
