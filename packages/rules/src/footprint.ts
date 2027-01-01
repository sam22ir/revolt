import type { MapPoint } from "./base-state.ts";

/** A square of tiles: its first corner (the top one on the map) and how many across. */
export interface Footprint extends MapPoint {
  readonly span: number;
}

/**
 * The squares a place `span` tiles wide stands on, from the one tile that names it: its middle when the span is odd, and the first of the
 * middle ones when it is even. Everything on the map follows this one rule.
 */
export const squaresOf = (at: MapPoint, span: number): Footprint => ({ x: at.x - ((span - 1) >> 1), y: at.y - ((span - 1) >> 1), span });

/** The tiles of a footprint, with `ring` more all round it. */
export const footprintTiles = (f: Footprint, ring = 0): MapPoint[] => {
  const out: MapPoint[] = [];
  for (let y = f.y - ring; y < f.y + f.span + ring; y++) for (let x = f.x - ring; x < f.x + f.span + ring; x++) out.push({ x, y });
  return out;
};

/** The free tiles between two footprints: 0 when they touch, below 0 when they share a tile. */
export const footprintGap = (a: Footprint, b: Footprint): number =>
  Math.max(a.x - (b.x + b.span), b.x - (a.x + a.span), a.y - (b.y + b.span), b.y - (a.y + a.span));
