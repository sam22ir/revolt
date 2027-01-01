import type { World } from "./liberation.ts";
import { advance } from "./advance.ts";
import type { BaseState, MapPoint, MarchOutcome, MarchState } from "./base-state.ts";
import { MARCH_PLACES_FROM_HQ } from "./data/map.ts";
import { TROOPS } from "./data/troops.ts";
import { checkLoadout, HERO_LOADOUT_BLOCK_REASONS, type HeroLoadout, snapshotHeroes } from "./hero-loadout.ts";
import { COMBAT_TROOP_IDS, TROOP_IDS } from "./troop-id.ts";
import { hasTroops, subtractTroops, type Troops } from "./troops.ts";

export const MARCH_BLOCK_REASONS = [
  "no_troops",
  "not_enough_troops",
  "too_many_marches",
  "not_enough_fuel",
  "rally_only",
  "no_expedition",
  ...HERO_LOADOUT_BLOCK_REASONS,
] as const;

export type MarchBlockReason = (typeof MARCH_BLOCK_REASONS)[number];

export type MarchStartResult =
  | { readonly ok: true; readonly state: BaseState }
  | { readonly ok: false; readonly reason: MarchBlockReason; readonly state: BaseState };

export const tileDistance = (a: MapPoint, b: MapPoint): number => Math.hypot(a.x - b.x, a.y - b.y);

/** Tiles per minute of the slowest unit sent; 0 if nothing is sent. */
export const marchSpeed = (troops: Troops): number => {
  let speed = Infinity;
  for (const id of TROOP_IDS) if (troops[id] > 0) speed = Math.min(speed, TROOPS[id].speed);
  return speed === Infinity ? 0 : speed;
};

/** One-way travel time in whole milliseconds; at least one second. `speedBonus` is the shepherds' lessons (0.12 = 12% faster). */
export const travelMs = (from: MapPoint, to: MapPoint, troops: Troops, speedBonus = 0): number => {
  const speed = marchSpeed(troops) * (1 + Math.max(0, speedBonus));
  if (speed === 0) return Infinity;
  return Math.max(1000, Math.ceil((tileDistance(from, to) / speed) * 60_000));
};

export interface MarchTiming {
  readonly departAt: number;
  readonly arriveAt: number;
  readonly returnAt: number;
}

/** Leaves at `now`, fights on arrival, comes back the same way at the same speed. A night attack waits `waitMs` for the dark first. */
export const planMarch = (from: MapPoint, to: MapPoint, troops: Troops, now: number, speedBonus = 0, waitMs = 0): MarchTiming => {
  const leg = travelMs(from, to, troops, speedBonus);
  return { departAt: now, arriveAt: now + waitMs + leg, returnAt: now + waitMs + 2 * leg };
};

/** The fuel a march burns on leaving: the vehicles in it, at their rate each. Zero for troops on foot. */
export const marchFuelCost = (troops: Troops): number => {
  let fuel = 0;
  for (const id of TROOP_IDS) fuel += troops[id] * TROOPS[id].fuelPerMarch;
  return fuel;
};

/**
 * Marches that take up a place: every group out of the camp, the soldiers building for the alliance and those in the tents among them.
 * Only fighters lent to a friend take none.
 */
export const marchesOut = (state: Pick<BaseState, "marches" | "expedition">): number => state.marches.filter((m) => m.guard === undefined).length + (state.expedition === undefined ? 0 : 1);

/** How many marches a camp may have out at once: more as its command post grows. */
export const marchPlaces = (hqLevel: number): number => MARCH_PLACES_FROM_HQ.filter((from) => hqLevel >= from).length || 1;

/** Whether another march may leave. */
export const marchPlaceFree = (state: Pick<BaseState, "marches" | "expedition" | "levels">): boolean => marchesOut(state) < marchPlaces(state.levels.hq);

/** Checks a march against an already-advanced state. `loadout` is the heroes it takes, if any; `from` the fighters it is taken from (the expedition camp's, src/expedition.ts). */
export const checkMarch = (state: BaseState, troops: Troops, loadout: HeroLoadout | null = null, from: Troops = state.troops): MarchBlockReason | null => {
  if (!COMBAT_TROOP_IDS.some((id) => troops[id] > 0)) return "no_troops";
  if (!hasTroops(from, troops)) return "not_enough_troops";
  if (!marchPlaceFree(state)) return "too_many_marches";
  if (state.resources.fuel < marchFuelCost(troops)) return "not_enough_fuel";
  return loadout === null ? null : checkLoadout(state, loadout);
};

/** Checks troops that leave without a battle ahead (to a building, to a friend): any type counts, trucks included, and the vehicles' fuel is paid as for a march. */
export const checkTransport = (state: BaseState, troops: Troops): MarchBlockReason | null => {
  if (!TROOP_IDS.some((id) => troops[id] > 0)) return "no_troops";
  if (!hasTroops(state.troops, troops)) return "not_enough_troops";
  if (state.resources.fuel < marchFuelCost(troops)) return "not_enough_fuel";
  return null;
};

/**
 * Sends `march` (its id, target and timing decided by the map server) at `now`, with the heroes
 * in `loadout` if any: its troops leave home until it returns, and the heroes stay out with it.
 */
export const startMarch = (
  state: BaseState,
  march: Omit<MarchState, "outcome" | "heroes">,
  now: number,
  world: World,
  loadout: HeroLoadout | null = null,
): MarchStartResult => {
  const s = advance(state, now, world);
  const tents = march.expedition === true ? s.expedition : undefined;
  if (march.expedition === true && (tents === undefined || now < tents.arriveAt || tents.homeAt !== undefined)) return { ok: false, reason: "no_expedition", state: s };
  const reason = checkMarch(s, march.troops, loadout, tents?.troops);
  if (reason !== null) return { ok: false, reason, state: s };
  const heroes = loadout === null ? undefined : snapshotHeroes(s.heroes, loadout);
  const entry: MarchState = { ...march, ...(heroes === undefined ? {} : { heroes }), outcome: null };
  const left = tents === undefined ? { troops: subtractTroops(s.troops, march.troops) } : { expedition: { ...tents, troops: subtractTroops(tents.troops, march.troops) } };
  return { ok: true, state: { ...s, ...left, resources: { ...s.resources, fuel: s.resources.fuel - marchFuelCost(march.troops) }, marches: [...s.marches, entry] } };
};

/**
 * Records the battle outcome on the march. Idempotent: a march that is gone or already
 * has an outcome is left alone (`changed: false`).
 */
export const settleMarch = (state: BaseState, marchId: string, outcome: MarchOutcome): { state: BaseState; changed: boolean } => {
  const i = state.marches.findIndex((m) => m.id === marchId);
  const m = state.marches[i];
  if (m === undefined || m.outcome !== null) return { state, changed: false };
  const marches = [...state.marches];
  marches[i] = { ...m, outcome };
  return { state: { ...state, marches }, changed: true };
};
