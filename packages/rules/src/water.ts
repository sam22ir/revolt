import { MAP_SIZE } from "./data/map.ts";
import { GEO_LAGOON, GEO_OASIS, GEO_WADI, geographyOf, type Geography } from "./geography.ts";

const WET = GEO_WADI | GEO_OASIS | GEO_LAGOON;

/** Whether no river, pool or lagoon lies under a square `span` tiles wide whose first corner is (x, y), nor within `reach` tiles round it. */
export const isDry = (g: Geography, x: number, y: number, span: number, reach: number): boolean => {
  for (let ty = Math.max(0, y - reach); ty <= Math.min(g.size - 1, y + span - 1 + reach); ty++) {
    for (let tx = Math.max(0, x - reach); tx <= Math.min(g.size - 1, x + span - 1 + reach); tx++) {
      if (((g.flags[ty * g.size + tx] ?? 0) & WET) !== 0) return false;
    }
  }
  return true;
};

/** `isDry` for the map of `seed`. */
export const dryGround = (seed: number, x: number, y: number, span: number, reach: number, size: number = MAP_SIZE): boolean => isDry(geographyOf(seed, size), x, y, span, reach);

/** Rings searched for dry ground when a place that was picked stands too near the water. */
const DRY_REACH = 5;

/**
 * Places that keep their number while those that do not fit where they were picked (by default: would stand in or against a river) step aside: to
 * the nearest tile `ok` accepts and that `fits`, in rings, always the same one. A place with nowhere to go `spacing` tiles from the others becomes null.
 */
export const stepAside = <T extends { readonly x: number; readonly y: number }>(g: Geography, picks: readonly T[], spacing: number, ok: (x: number, y: number) => boolean, fits: (x: number, y: number) => boolean = (x, y) => isDry(g, x, y, 1, 1)): (T | null)[] => {
  const out: (T | null)[] = picks.map((p) => (fits(p.x, p.y) ? p : null));
  picks.forEach((p, i) => {
    for (let r = 1; r <= DRY_REACH && out[i] === null; r++) {
      for (let y = p.y - r; y <= p.y + r && out[i] === null; y++) {
        for (let x = p.x - r; x <= p.x + r && out[i] === null; x++) {
          if (Math.max(Math.abs(x - p.x), Math.abs(y - p.y)) !== r || x < 0 || y < 0 || x >= g.size || y >= g.size) continue;
          if (!ok(x, y) || !fits(x, y)) continue;
          if (out.some((q, j) => j !== i && q !== null && Math.max(Math.abs(q.x - x), Math.abs(q.y - y)) < spacing)) continue;
          out[i] = { ...p, x, y };
        }
      }
    }
  });
  return out;
};
