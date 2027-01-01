import type { MapPoint } from "./base-state.ts";
import { MAP_SIZE, REGION_CELL } from "./data/map.ts";
import { SIGHT_SPAN } from "./data/footprints.ts";
import { footprintGap, type Footprint } from "./footprint.ts";
import { GEO_LAGOON, GEO_OASIS, GEO_ROAD, GEO_WADI, type Geography } from "./geography.ts";
import { sightFootprint } from "./map-footprint.ts";
import { regionGrid } from "./regions.ts";
import { terrainAt, type TerrainId } from "./terrain.ts";

export const SIGHT_IDS = ["peak", "gorge", "roman_city", "oasis", "ksar"] as const;
export type SightId = (typeof SIGHT_IDS)[number];

/** One of the sights inland: nobody's, and nothing may be put on its ground. Its tile is the second of its four squares, each way. */
export interface MapSight extends MapPoint {
  readonly id: SightId;
}

/** The regions a sight may take (the first with fitting ground that no other sight has), and the land it needs. */
const WANTS: Readonly<Record<SightId, { readonly regions: readonly number[]; readonly land: TerrainId }>> = {
  peak: { regions: [14, 20, 25, 19], land: "mountain" },
  gorge: { regions: [19, 25, 20, 26], land: "hills" },
  roman_city: { regions: [20, 26, 25, 31], land: "plain" },
  oasis: { regions: [32, 33, 31, 34], land: "plain" },
  ksar: { regions: [34, 35, 33, 26], land: "plain" },
};
const WATER_OR_ROAD = GEO_WADI | GEO_ROAD | GEO_OASIS | GEO_LAGOON;
/** How far past its region's cell a sight is looked for, in tiles. */
const PAST_CELL = 4;

/**
 * Where the sights stand: for each the best free ground of its region, near the middle, off the roads and the water, with a free tile between it
 * and everything in `taken` (what never moves: fortresses, sites, villages). A pure function of the map and `taken`.
 */
export const placeSights = (seed: number, geography: Geography, taken: readonly Footprint[], size: number = MAP_SIZE): MapSight[] => {
  const across = Math.ceil(size / REGION_CELL);
  if (across < 6) return [];
  const regions = regionGrid(seed, size);
  const lands = new Map<number, TerrainId>();
  const land = (x: number, y: number): TerrainId => {
    const i = y * size + x;
    const known = lands.get(i);
    if (known !== undefined) return known;
    const t = terrainAt(seed, x, y);
    lands.set(i, t);
    return t;
  };
  /** How much of the ground is of the kind wanted, or null when a sight cannot stand there. */
  const ground = (f: Footprint, want: TerrainId): number | null => {
    let good = 0;
    for (let y = f.y; y < f.y + f.span; y++)
      for (let x = f.x; x < f.x + f.span; x++) {
        if (((geography.flags[y * size + x] ?? 0) & WATER_OR_ROAD) !== 0) return null;
        const t = land(x, y);
        // The peak rises from the mountains; everything else stands clear of them, or a rock face would hide it.
        if (t === "mountain" && want !== "mountain") return null;
        if (t === want) good++;
      }
    // Nothing high in front of it either.
    const edge = f.x + f.span;
    const low = f.y + f.span;
    if (want !== "mountain" && [[edge, low], [edge, low - 1], [edge - 1, low]].some(([x, y]) => land(x!, y!) === "mountain")) return null;
    return good;
  };
  const used = new Set<number>();
  const out: MapSight[] = [];
  for (const id of SIGHT_IDS) {
    for (const region of WANTS[id].regions) {
      if (used.has(region)) continue;
      const x0 = (region % across) * REGION_CELL;
      const y0 = Math.floor(region / across) * REGION_CELL;
      let best: MapPoint | null = null;
      let most = Number.NEGATIVE_INFINITY;
      for (let y = Math.max(y0 - PAST_CELL, SIGHT_SPAN); y < Math.min(y0 + REGION_CELL + PAST_CELL, size - SIGHT_SPAN); y++)
        for (let x = Math.max(x0 - PAST_CELL, SIGHT_SPAN); x < Math.min(x0 + REGION_CELL + PAST_CELL, size - SIGHT_SPAN); x++) {
          if (regions[y * size + x] !== region) continue;
          const f = sightFootprint({ x, y });
          const good = ground(f, WANTS[id].land);
          if (good === null || taken.some((t) => footprintGap(t, f) < 1)) continue;
          const score = good * 3 - Math.hypot(x0 + REGION_CELL / 2 - x, y0 + REGION_CELL / 2 - y);
          if (score > most) {
            most = score;
            best = { x, y };
          }
        }
      if (best === null) continue;
      used.add(region);
      out.push({ id, ...best });
      break;
    }
  }
  return out;
};
