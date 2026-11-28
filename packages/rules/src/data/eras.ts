import { BUILDING_IDS, type BuildingId } from "../building-id.ts";
import type { EraId } from "../era-id.ts";
import { TROOP_IDS, type TroopId } from "../troop-id.ts";

const DAY_MS = 86_400_000;

/** A server leaves the liberation era this long after it opens (era plan: day 14), whatever the map looks like. */
export const ERA_TRANSITION_MS = 14 * DAY_MS;

/** The coming transition is announced this long before it (era plan: day 11), with its scenario. */
export const ERA_NOTICE_MS = 3 * DAY_MS;

/**
 * Troop types each era can train. The modern era's own types (snipers, tanks, trucks) come with its first batch;
 * until then it keeps the liberation era's infantry.
 */
export const ERA_TROOPS: Readonly<Record<EraId, readonly TroopId[]>> = {
  liberation: TROOP_IDS,
  modern: TROOP_IDS,
};

/** Buildings each era has. The modern era renames and extends them later (era plan: what turns into what). */
export const ERA_BUILDINGS: Readonly<Record<EraId, readonly BuildingId[]>> = {
  liberation: BUILDING_IDS,
  modern: BUILDING_IDS,
};
