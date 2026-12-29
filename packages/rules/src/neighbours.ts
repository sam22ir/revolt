import type { BaseState, MapPoint } from "./base-state.ts";
import { campLook } from "./camp-look.ts";
import {
  CALL_LEVELS,
  GROWTH_PER_HOUR,
  NEIGHBOUR_CAMPS,
  NEIGHBOUR_CAMPS_LEAST,
  NEIGHBOUR_FIGHTERS,
  NEIGHBOUR_LEVEL_FROM,
  STANDING_FROM,
} from "./data/neighbours.ts";
import { NPC_LEVELS, MAX_TARGET_LEVEL } from "./data/npcs.ts";
import { ZERO_TROOPS, type Troops } from "./troops.ts";

/** What a camp has lived through at `now`: what it had at `since`, and a little for every hour after. Time going back adds nothing. */
export const grownAt = (grown: number, since: number, now: number): number => {
  const top = NEIGHBOUR_LEVEL_FROM[NEIGHBOUR_LEVEL_FROM.length - 1]!;
  return Math.min(Math.max(grown, top), grown + (Math.max(0, now - since) / 3_600_000) * GROWTH_PER_HOUR);
};

/** A camp's level, 1 to 10, from what it has lived through. */
export const neighbourLevel = (grown: number): number => 1 + NEIGHBOUR_LEVEL_FROM.filter((from) => grown >= from).length;

/** Its picture on the map, as a player's camp of that command post level. */
export const neighbourLook = (level: number): number => campLook(level);

export const neighbourFighters = (level: number): number => NEIGHBOUR_FIGHTERS[Math.min(NEIGHBOUR_FIGHTERS.length, Math.max(1, Math.floor(level))) - 1]!;

/** Fighters sent for each defender. */
const PARTY = 1.8;

/** The strongest post a camp of this level can take with two thirds of its fighters. */
export const neighbourTarget = (level: number): number => {
  const send = (neighbourFighters(level) * 2) / 3;
  let best = 1;
  for (const def of NPC_LEVELS) if (def.level <= MAX_TARGET_LEVEL && def.defenders.infantry * PARTY <= send) best = def.level;
  return best;
};

/** The fighters a camp sends on a post of `target`: enough, and no more than two thirds. */
export const neighbourParty = (level: number, target: number): Troops => {
  const need = Math.ceil((NPC_LEVELS[target - 1]?.defenders.infantry ?? 1) * PARTY);
  return { ...ZERO_TROOPS, infantry: Math.min(Math.max(8, need), Math.ceil((neighbourFighters(level) * 2) / 3)) };
};

/** How many computer-run camps a map with `real` players' camps has. */
export const neighbourCount = (real: number): number => Math.max(NEIGHBOUR_CAMPS_LEAST, NEIGHBOUR_CAMPS - Math.floor(Math.max(0, real) / 2));

/** The level of the raiders a player whose camp has come to `look` is called against; `roll` is in [0, 1). */
export const callLevel = (look: number, roll: number): number => {
  const [lo, hi] = CALL_LEVELS[Math.min(CALL_LEVELS.length, Math.max(1, Math.floor(look))) - 1]!;
  return Math.min(hi, lo + Math.floor(roll * (hi - lo + 1)));
};

/** How often the player helped alliance `ally`. */
export const helpsGiven = (s: Pick<BaseState, "friends">, ally: number): number => s.friends?.[String(ally)] ?? 0;

/** The player's standing with an alliance they helped `helps` times: 0 (strangers) to 4. */
export const standing = (helps: number): number => STANDING_FROM.filter((from) => helps >= from).length - 1;

/** One more time the player came to the aid of `ally`. */
export const befriend = (s: BaseState, ally: number): BaseState => ({ ...s, friends: { ...s.friends, [String(ally)]: helpsGiven(s, ally) + 1 } });

export const tilesApart = (a: MapPoint, b: MapPoint): number => Math.max(Math.abs(a.x - b.x), Math.abs(a.y - b.y));
