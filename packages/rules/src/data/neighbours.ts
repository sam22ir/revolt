/**
 * The neighbours (GDD §4.14): camps and alliances of the movement that the game itself runs, so the country is alive before enough players
 * live in it. They grow, march on the army's posts, take a region's fortress now and then, and call for help when the army comes for them.
 * They never touch a player. A player always sees that they are run by the game.
 */

/** The computer-run alliances, by number: their name is `neighbour.ally.<n>`. The tag is drawn on the map, like a player alliance's. */
export const NEIGHBOUR_ALLIES = [{ tag: "CDR" }, { tag: "LMP" }, { tag: "DUN" }, { tag: "OLV" }] as const;

/** Camps have names of their own: `neighbour.camp.<n>`. */
export const NEIGHBOUR_NAMES = 40;

/** Camps on a map nobody lives in yet; each two real camps take the place of one, down to the least. */
export const NEIGHBOUR_CAMPS = 40;
export const NEIGHBOUR_CAMPS_LEAST = 10;

/** Every real camp has at least this many neighbours within this many tiles, none nearer than the third number. */
export const NEIGHBOURS_EACH = 3;
export const NEIGHBOUR_REACH = 14;
export const NEIGHBOUR_LEAST = 5;

/** Growth: what a camp needs to have lived through to be of level 2, 3, ... 10. */
export const NEIGHBOUR_LEVEL_FROM: readonly number[] = [8, 20, 40, 70, 110, 160, 225, 305, 400];
/** Fighters at home, by level. */
export const NEIGHBOUR_FIGHTERS: readonly number[] = [20, 45, 90, 160, 270, 420, 650, 950, 1400, 2000];
export const GROWTH_PER_HOUR = 0.5;
export const GROWTH_PER_WIN = 2;
export const GROWTH_PER_RESCUE = 4;
/** What the army's raiders take when nobody comes. */
export const LOSS_PER_RAID = 6;

/** A camp marches again after somewhere between these. */
export const NEIGHBOUR_REST_MS: readonly [number, number] = [9 * 60_000, 24 * 60_000];
/** How far a camp looks for a post to attack, in tiles. */
export const NEIGHBOUR_HUNT = 20;

/** A player's neighbours call for help this long after the last call, and wait this long for it. */
export const CALL_EVERY_MS = 25 * 60_000;
export const CALL_FIRST_MS = 2 * 60_000;
export const CALL_WAITS_MS = 45 * 60_000;
/** Calls come from camps this near to the player. */
export const CALL_REACH = 26;
/** The ladder levels of the raiders a player is called against, by how far the player's own camp has come (campLook 1 to 4). */
export const CALL_LEVELS: readonly (readonly [number, number])[] = [[1, 3], [3, 6], [6, 10], [9, 14]];
/** A camp nobody helped smokes this long. */
export const HURT_MS = 3 * 60 * 60_000;

/** Regions one computer-run alliance holds at most, and how long it rests between two fortresses. */
export const NEIGHBOUR_REGIONS = 1;
export const NEIGHBOUR_SIEGE_EVERY_MS = 6 * 60 * 60_000;

/** Helped this often, an alliance sends its nearest camps along when the player calls a rally. */
export const FRIEND_FROM = 3;
/** The camps that come along, at most, and how near the target they must live. */
export const FRIEND_CAMPS = 3;
export const FRIEND_REACH = 45;
/** The share of its fighters a friend sends. */
export const FRIEND_SHARE = 0.4;

/** What a player's standing with an alliance is called, by the times they helped: `neighbour.standing.<n>`. */
export const STANDING_FROM: readonly number[] = [0, 1, FRIEND_FROM, 10, 25];
