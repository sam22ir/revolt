import { isLantern } from "./alliance-building-id.ts";
import type { MapPoint } from "./base-state.ts";
import { squaresOf, type Footprint } from "./footprint.ts";

/**
 * The squares of the map an alliance's places stand on. A headquarters has its own tile in the middle of HQ_SPAN by HQ_SPAN; a building has
 * it as the first corner (the top one on the map) of ALLIANCE_BUILDING_SPAN by ALLIANCE_BUILDING_SPAN; a lantern post takes one.
 */
export const HQ_SPAN = 3;
export const ALLIANCE_BUILDING_SPAN = 2;
export const LANTERN_SPAN = 1;

/** `building` may also be "lantern", the kind a leader asks for. */
export const buildingSpan = (building: string): number => (building === "lantern" || isLantern(building) ? LANTERN_SPAN : ALLIANCE_BUILDING_SPAN);

export const buildingFootprint = (building: string, at: MapPoint): Footprint => squaresOf(at, buildingSpan(building));

export const hqFootprint = (at: MapPoint): Footprint => squaresOf(at, HQ_SPAN);
