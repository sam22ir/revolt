import { isLantern } from "./alliance-building-id.ts";
import type { MapPoint } from "./base-state.ts";

/**
 * The squares of the map an alliance's places stand on. A headquarters has its own tile in the middle of HQ_SPAN by HQ_SPAN; a building has
 * it as the first corner (the top one on the map) of ALLIANCE_BUILDING_SPAN by ALLIANCE_BUILDING_SPAN; a lantern post takes one.
 */
export const HQ_SPAN = 3;
export const ALLIANCE_BUILDING_SPAN = 2;
export const LANTERN_SPAN = 1;

/** A square of tiles: its first corner and how many across. */
export interface Footprint extends MapPoint {
  readonly span: number;
}

/** `building` may also be "lantern", the kind a leader asks for. */
export const buildingSpan = (building: string): number => (building === "lantern" || isLantern(building) ? LANTERN_SPAN : ALLIANCE_BUILDING_SPAN);

export const buildingFootprint = (building: string, at: MapPoint): Footprint => ({ x: at.x, y: at.y, span: buildingSpan(building) });

export const hqFootprint = (at: MapPoint): Footprint => ({ x: at.x - (HQ_SPAN - 1) / 2, y: at.y - (HQ_SPAN - 1) / 2, span: HQ_SPAN });

/** The tiles of a footprint, with `ring` more all round it. */
export const footprintTiles = (f: Footprint, ring = 0): MapPoint[] => {
  const out: MapPoint[] = [];
  for (let y = f.y - ring; y < f.y + f.span + ring; y++) for (let x = f.x - ring; x < f.x + f.span + ring; x++) out.push({ x, y });
  return out;
};

/** The free tiles between two footprints: 0 when they touch, below 0 when they share a tile. */
export const footprintGap = (a: Footprint, b: Footprint): number =>
  Math.max(a.x - (b.x + b.span), b.x - (a.x + a.span), a.y - (b.y + b.span), b.y - (a.y + a.span));
