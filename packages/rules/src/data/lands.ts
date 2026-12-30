import type { Resources } from "../resources.ts";

const HOUR_MS = 60 * 60_000;

/**
 * One world, three lands (GDD §2.4), and what it costs to live away from home. Every number is a placeholder.
 *
 * Which land each region of the map belongs to, row by row as the region ids go (six by six): `a` Tamoura, the mountains down to the desert;
 * `v` Lanrei, the rivers and rice on the right; `i` Cimarela, the palm coast at the top. Twelve regions each. Rows are y, columns x.
 */
export const REGION_LANDS: readonly string[] = [
  "iiiiii",
  "iiivvv",
  "iiavvv",
  "iaavvv",
  "aaavvv",
  "aaaaaa",
];

/** A camp on foreign ground, outside its alliance's: how much less it produces, how much slower its marches and its healing are. */
export const ABROAD_PRODUCTION = 0.2;
export const ABROAD_MARCH = 0.15;
export const ABROAD_HEAL = 0.15;
/** Once the alliance's ground no longer holds the camp, the price waits this long. */
export const SHELTER_GRACE_MS = 24 * HOUR_MS;

/** Moving the whole camp to another place on the map or onto the alliance's ground: the price for each level of the command post, and the rest after it. */
export const LAND_MOVE_COST_PER_LEVEL: Partial<Resources> = { food: 150, funds: 150 };
export const LAND_MOVE_REST_MS = 12 * HOUR_MS;

/** The expedition camp: from which level of the command post, the price and the fighters it takes for each of its levels. */
export const EXPEDITION_MIN_HQ = 5;
export const EXPEDITION_COST_PER_LEVEL: Partial<Resources> = { food: 60, funds: 60 };
export const EXPEDITION_ROOM_PER_LEVEL = 30;

/** How long an expedition takes to where it pitches its tents, and home again. */
export const EXPEDITION_TRIP_MS = 20 * 60_000;
