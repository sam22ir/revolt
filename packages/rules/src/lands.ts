import { DEFAULT_BACKGROUND, type BackgroundId } from "./background.ts";
import type { BaseState } from "./base-state.ts";
import { MAP_SIZE } from "./data/map.ts";
import { ABROAD_HEAL, ABROAD_MARCH, ABROAD_PRODUCTION, LAND_MOVE_COST_PER_LEVEL, LAND_MOVE_REST_MS, REGION_LANDS } from "./data/lands.ts";
import { regionAt, type RegionId } from "./regions.ts";
import { canAfford, mapResources, type Resources } from "./resources.ts";

/**
 * One world, one map, three lands that touch (GDD §2.4): every region of the map belongs to one land, so the lands meet along region borders.
 * Players of all lands live on it together.
 */
export const landOfRegion = (region: RegionId): BackgroundId => LAND_CODES[REGION_LANDS[Math.floor(region / 6)]?.[region % 6] ?? "a"] ?? DEFAULT_BACKGROUND;

const LAND_CODES: Readonly<Record<string, BackgroundId>> = { a: "algeria", v: "vietnam", i: "island" };

/** The land a tile lies in. */
export const landAt = (seed: number, x: number, y: number, size: number = MAP_SIZE): BackgroundId => landOfRegion(regionAt(seed, x, y, size));

/** Whether a camp pays the price of living abroad: not in its own land, and its alliance's ground does not hold it (nor did a day ago). */
export const isAbroad = (p: { readonly home: BackgroundId; readonly land: BackgroundId; readonly shelterUntil: number }, now: number): boolean => p.land !== p.home && now >= p.shelterUntil;

/** What being abroad takes from `stat`, as a share. */
export const abroadLoss = (state: Pick<BaseState, "abroad">, stat: string): number => {
  if (state.abroad !== true) return 0;
  return stat === "march_speed" ? ABROAD_MARCH : stat === "heal_time" ? ABROAD_HEAL : 0;
};

export const abroadProduction = (state: Pick<BaseState, "abroad">): number => (state.abroad === true ? 1 - ABROAD_PRODUCTION : 1);

export const landMoveCost = (hqLevel: number): Resources => mapResources((id) => (LAND_MOVE_COST_PER_LEVEL[id] ?? 0) * Math.max(1, Math.floor(hqLevel)));

export const LAND_BLOCK_REASONS = ["marches_out", "moved_lately", "no_room", "no_ground", "expedition_out"] as const;
export type LandBlockReason = (typeof LAND_BLOCK_REASONS)[number] | "insufficient";

/** Why the whole camp cannot leave now, or null. Everyone must be home, and it rests between two moves. */
export const checkLandMove = (state: BaseState, movedAt: number | null, now: number): LandBlockReason | null => {
  if (movedAt !== null && now < movedAt + LAND_MOVE_REST_MS) return "moved_lately";
  if (state.marches.length > 0) return "marches_out";
  if (state.expedition !== undefined) return "expedition_out";
  return canAfford(state.resources, landMoveCost(state.levels.hq)) ? null : "insufficient";
};
