import type { MapPoint } from "./base-state.ts";
import { NPC_SIZE_FROM, NPC_SPANS, SIGHT_SPAN, SITE_SPAN, TENTS_SPAN, VILLAGE_SPAN } from "./data/footprints.ts";
import { BASE_SPAN, STRONGHOLD_SPAN } from "./data/map.ts";
import { NPC_LEVELS } from "./data/npcs.ts";
import { squaresOf, type Footprint } from "./footprint.ts";

/** The squares each place of the map stands on. An alliance's are in alliance-footprint.ts. */
export const npcSpan = (level: number): number => {
  const kind = NPC_LEVELS[level - 1]?.kind;
  if (kind === undefined) return 1;
  if (kind === "fortified_line") return STRONGHOLD_SPAN;
  return NPC_SPANS[kind][NPC_SIZE_FROM.filter((from) => level >= from).length]!;
};

export const npcFootprint = (n: MapPoint & { readonly level: number }): Footprint => squaresOf(n, npcSpan(n.level));
export const campFootprint = (at: MapPoint): Footprint => squaresOf(at, BASE_SPAN);
export const tentsFootprint = (at: MapPoint): Footprint => squaresOf(at, TENTS_SPAN);
export const villageFootprint = (at: MapPoint): Footprint => squaresOf(at, VILLAGE_SPAN);
export const siteFootprint = (at: MapPoint): Footprint => squaresOf(at, SITE_SPAN);
export const sightFootprint = (at: MapPoint): Footprint => squaresOf(at, SIGHT_SPAN);
