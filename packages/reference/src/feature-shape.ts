import { geographyOf, type GeoTile } from "@revolt/rules";
import { hash01 } from "./terrain-props.ts";

/** Chaikin passes that round a path's tile-by-tile steps into a curve. */
const SMOOTH = 4;
/** Tiles cut from each end of a road, so it stops at the stronghold's plate instead of running under the sprite. */
const ROAD_TRIM = 0.55;

/** A point in tile coordinates and the local width factor of the band through it. */
export type Pt = { x: number; y: number; w: number };

/** A path's extent in tile coordinates, so a range that misses it skips the whole path. */
export interface Box {
  readonly x0: number;
  readonly x1: number;
  readonly y0: number;
  readonly y1: number;
}

export interface Path {
  readonly pts: Pt[];
  readonly box: Box;
}

const pathOf = (pts: Pt[]): Path => {
  const box = { x0: Infinity, x1: -Infinity, y0: Infinity, y1: -Infinity };
  for (const p of pts) {
    box.x0 = Math.min(box.x0, p.x);
    box.x1 = Math.max(box.x1, p.x);
    box.y0 = Math.min(box.y0, p.y);
    box.y1 = Math.max(box.y1, p.y);
  }
  return { pts, box };
};

/** Chaikin corner cutting in tile space; keeps both end points. */
const smooth = (pts: readonly Pt[], passes: number): Pt[] => {
  let cur: Pt[] = [...pts];
  for (let k = 0; k < passes && cur.length > 2; k++) {
    const next: Pt[] = [cur[0]!];
    for (let i = 0; i < cur.length - 1; i++) {
      const a = cur[i]!, b = cur[i + 1]!;
      const at = (k: number): Pt => ({ x: a.x * (1 - k) + b.x * k, y: a.y * (1 - k) + b.y * k, w: a.w * (1 - k) + b.w * k });
      next.push(at(0.25), at(0.75));
    }
    next.push(cur[cur.length - 1]!);
    cur = next;
  }
  return cur;
};

/** Removes `trim` tiles of length from each end of a polyline. */
const trimEnds = (pts: Pt[], trim: number): Pt[] => {
  const cut = (line: Pt[]): Pt[] => {
    let left = trim;
    while (line.length > 2) {
      const a = line[0]!, b = line[1]!;
      const d = Math.hypot(b.x - a.x, b.y - a.y);
      if (d > left) {
        line[0] = { x: a.x + ((b.x - a.x) * left) / d, y: a.y + ((b.y - a.y) * left) / d, w: a.w };
        return line;
      }
      left -= d;
      line.shift();
    }
    return line;
  };
  return cut(cut(pts).reverse()).reverse();
};

/**
 * A path's tile centres in tile coordinates (x + 0.5, y + 0.5 is the middle of a tile), each nudged by up to `jitter` tiles so
 * the curve does not follow the grid, with a width factor between `wLo` and `wHi`. The ends stay put so paths still meet.
 */
const centres = (path: readonly GeoTile[], salt: number, jitter: number, wLo: number, wHi: number): Pt[] =>
  path.map((t, i) => {
    const end = i === 0 || i === path.length - 1;
    const j = end ? 0 : jitter;
    return { x: t.x + 0.5 + (hash01(t.x, t.y, salt) - 0.5) * 2 * j, y: t.y + 0.5 + (hash01(t.x, t.y, salt + 1) - 0.5) * 2 * j, w: wLo + hash01(t.x, t.y, salt + 2) * (wHi - wLo) };
  });

export interface ShapedFeatures {
  readonly wadis: Path[];
  readonly roads: Path[];
  readonly oases: GeoTile[];
}

/** The map's dry riverbeds and dirt roads as smooth polylines in tile coordinates, and its oases, from the map seed. */
export const shapeFeatures = (terrainSeed: number, size: number): ShapedFeatures => {
  const geo = geographyOf(terrainSeed, size);
  return {
    wadis: geo.wadis.map((w) => pathOf(smooth(centres(w, 70, 0.35, 0.65, 1.35), SMOOTH))),
    roads: geo.roads.map((r) => pathOf(trimEnds(smooth(centres(r, 80, 0.2, 0.9, 1.1), SMOOTH), ROAD_TRIM))),
    oases: [...geo.oases],
  };
};
