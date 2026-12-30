import type { AllianceBuildingId } from "./alliance-building-id.ts";
import { ALLIANCE_BUILD_MS, ALLIANCE_BUILDING_COST_GROWTH, ALLIANCE_BUILDING_WORKER_GROWTH, ALLIANCE_BUILDINGS } from "./data/alliance-buildings.ts";
import { mapResources, type Resources } from "./resources.ts";

/** The level a building stands at and works at: 0 while it is first built. One saved before buildings had levels is of level 1. */
export const siteLevel = (site: { readonly level?: number; readonly completedAt: number | null }): number => site.level ?? (site.completedAt === null ? 0 : 1);

/** What raising a building to `level` asks: the donation, the workers, and how long they build once they are all there. */
export const buildNeeds = (building: AllianceBuildingId, level: number): { readonly donation: Resources; readonly workers: number; readonly ms: number } => {
  const def = ALLIANCE_BUILDINGS[building];
  const i = Math.min(ALLIANCE_BUILDING_COST_GROWTH.length, Math.max(1, Math.floor(level))) - 1;
  return {
    donation: mapResources((id) => Math.round(def.donation[id] * ALLIANCE_BUILDING_COST_GROWTH[i]!)),
    workers: Math.round(def.workers * ALLIANCE_BUILDING_WORKER_GROWTH[i]!),
    ms: ALLIANCE_BUILD_MS[i]!,
  };
};
