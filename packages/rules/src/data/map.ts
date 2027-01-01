/** One map per server (GDD §5). Placeholder size for M3. Tiles are 0..MAP_SIZE-1 on both axes. */
export const MAP_SIZE = 192;

/**
 * Tiles per region cell. Each cell holds one region site, so MAP_SIZE 64 gives
 * about 4x4 regions. Changing it changes every region id; treat it as a balance-level constant.
 */
export const REGION_CELL = 32;

/**
 * Roaming NPC targets alive at once, per level (index 0 = level 1): many of the first levels, a few of the last. The strongholds
 * (STRONGHOLD_LEVEL) are not among them: they are fixed, one per region (see `strongholdTile`).
 */
export const NPC_COUNT_BY_LEVEL: readonly number[] = [54, 44, 36, 30, 12, 24, 20, 17, 14, 7, 10, 8, 7, 6, 4];

/** Cimarela's lagoon (src/lagoon.ts): its radius in tiles at least and at most, the tiles kept between it and a region's fortress, and half the width of its mouth. */
export const LAGOON_MIN = 7;
export const LAGOON_MAX = 15;
export const LAGOON_MARGIN = 6;
export const LAGOON_MOUTH = 3.5;

/** The command post's level that opens the first, second, third and fourth place for a march: how many groups may be out at once. */
export const MARCH_PLACES_FROM_HQ: readonly number[] = [1, 1, 4, 7];
/** The most marches anyone may have out at once. */
export const MAX_MARCHES = MARCH_PLACES_FROM_HQ.length;

/** Free tiles kept between the squares of a new camp, hall or target and those of anything already on the map. */
export const PLACEMENT_SPACING = 1;

/** Free tiles kept round roaming targets and new players' camps while the map has room for it, so they do not crowd together. */
export const SCATTER_SPACING = 2;

/** Tiles along each map edge where no base or alliance HQ goes, so none stands against the frontier fence. */
export const BASE_EDGE_MARGIN = 3;

/** A camp stands on this many tiles by this many, its own tile being the first of them (see `squaresOf`; every other size is in data/footprints.ts and alliance-footprint.ts). */
export const BASE_SPAN = 2;

/** Dry tiles between a base, alliance HQ or target and the nearest river or pool, so nothing stands in the water. */
export const BASE_WATER_CLEARANCE = 1;

/** A region's fortress stands on this many tiles by this many, its own tile being the middle one. */
export const STRONGHOLD_SPAN = 5;

/** Tiles between the middle of a region's fortress and the nearest square of anything else when it is placed. */
export const STRONGHOLD_SPACING = 5;

/** Free tiles kept between a fortress's squares and anything set down later. */
export const STRONGHOLD_CLEARANCE = 2;

/** Tiles between a base or alliance HQ and the nearest mountain, so the rock never hides it. */
export const BASE_MOUNTAIN_CLEARANCE = 1;

/**
 * If a march has no battle outcome this long after it should have returned (the map
 * server lost it), its troops come home unharmed with no loot.
 */
export const MARCH_RESCUE_GRACE_MS = 60 * 60_000;
