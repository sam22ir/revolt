import { BUILDING_IDS, type BuildingId } from "../building-id.ts";
import type { EraId } from "../era-id.ts";
import { FIGHTER_IDS, TROOP_IDS, type TroopId } from "../troop-id.ts";

const DAY_MS = 86_400_000;

/** A server leaves the liberation era this long after it opens (era plan: day 14), whatever the map looks like. */
export const ERA_TRANSITION_MS = 14 * DAY_MS;

/** The coming transition is announced this long before it (era plan: day 11), with its scenario. */
export const ERA_NOTICE_MS = 3 * DAY_MS;

/** The last stretch before the jump (era plan: the final push): the sky darkens, a countdown shows and bonus missions open. */
export const ERA_FINAL_PUSH_MS = DAY_MS;

/** After the jump every base of the server is shielded this long, so nobody is raided while learning the new base. */
export const ERA_SHIELD_MS = 2 * 3_600_000;

/** Troop types each era can train: the three kinds of fighters in the first; infantry, snipers and tanks in the modern era. Trucks are logistics, not troops. */
export const ERA_TROOPS: Readonly<Record<EraId, readonly TroopId[]>> = {
  liberation: FIGHTER_IDS,
  modern: TROOP_IDS.filter((id) => id !== "scout" && id !== "saboteur"),
};

/** Buildings each era has. The modern era renames and extends them later (era plan: what turns into what). */
export const ERA_BUILDINGS: Readonly<Record<EraId, readonly BuildingId[]>> = {
  liberation: BUILDING_IDS.filter((id) => id !== "well" && id !== "oil_depot"),
  modern: BUILDING_IDS,
};
