import { footprintTiles, type Footprint } from "./alliance-footprint.ts";
import { BASE_EDGE_MARGIN, BASE_MOUNTAIN_CLEARANCE, BASE_SPAN, BASE_WATER_CLEARANCE, MAP_SIZE } from "./data/map.ts";
import { ZONE_CLEARANCE } from "./data/zones.ts";
import { terrainAt } from "./terrain.ts";
import { dryGround } from "./water.ts";
import { zoneAt } from "./zones.ts";

/**
 * Whether a base or alliance HQ (or a colonial target) may stand on (x, y) of a map `size` tiles wide: on it, clear of its edges, of
 * every mountain and all water, and of every contested zone by ZONE_CLEARANCE tiles.
 */
export const baseSiteOk = (seed: number, x: number, y: number, size: number = MAP_SIZE): boolean => {
  if (!Number.isInteger(x) || !Number.isInteger(y) || x < 0 || y < 0 || x >= size || y >= size) return false;
  if (Math.min(x, y, size - 1 - x, size - 1 - y) < BASE_EDGE_MARGIN) return false;
  for (let dy = -BASE_MOUNTAIN_CLEARANCE; dy <= BASE_MOUNTAIN_CLEARANCE; dy++) {
    for (let dx = -BASE_MOUNTAIN_CLEARANCE; dx <= BASE_MOUNTAIN_CLEARANCE; dx++) {
      if (terrainAt(seed, x + dx, y + dy) === "mountain") return false;
    }
  }
  return zoneAt(seed, x, y, size, ZONE_CLEARANCE) === null && dryGround(seed, x, y, BASE_SPAN, BASE_WATER_CLEARANCE, size);
};

/** Whether the land holds something on these squares: none of them on a mountain, in the water or off the map. */
export const groundOk = (seed: number, f: Footprint, size: number = MAP_SIZE): boolean =>
  footprintTiles(f).every((t) => t.x >= 0 && t.y >= 0 && t.x < size && t.y < size && terrainAt(seed, t.x, t.y) !== "mountain") && dryGround(seed, f.x, f.y, f.span, 0, size);
