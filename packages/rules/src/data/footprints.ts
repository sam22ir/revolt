import type { NpcKind } from "./npcs.ts";

/**
 * How many squares across everything on the map stands on, measured from its picture (a tile is 96 world px wide). The client draws each picture
 * to fit its squares, so what is seen and what is taken are the same.
 */
/** An expedition's tents. */
export const TENTS_SPAN = 1;
/** A village and its yards. */
export const VILLAGE_SPAN = 2;
/** A field or a quarry. */
export const SITE_SPAN = 1;
/** One of the country's sights (src/sights.ts). */
export const SIGHT_SPAN = 4;

/** The ladder's levels at which a kind of target grows: its second size, then its third. */
export const NPC_SIZE_FROM = [6, 11] as const;
/** A target's squares at its three sizes. A region's fortress has one size (STRONGHOLD_SPAN). */
export const NPC_SPANS: Readonly<Record<Exclude<NpcKind, "fortified_line">, readonly [number, number, number]>> = {
  patrol: [1, 1, 2],
  convoy: [1, 2, 2],
  outpost: [1, 2, 2],
  garrison: [2, 2, 3],
};
