const HOUR_MS = 60 * 60_000;

/**
 * The army against the lantern posts (GDD §4.7). Every number is a placeholder. An alliance with few posts is left alone; after that the
 * army comes for the last light of a chain, some evenings, and is seen hours before.
 */
export const DARK_FROM_POSTS = 2;
/** One day in this many, for each alliance. */
export const DARK_EVERY_DAYS = 2;
/** Hours after the day begins (the player's midnight) when it comes: the first of them, and how many there are. */
export const DARK_FIRST_HOUR = 19;
export const DARK_HOURS = 3;
export const DARK_SEEN_MS = 7 * HOUR_MS;
/** A victory counts for a post when it was won this near to it, in tiles. */
export const LANTERN_WATCH_RADIUS = 12;
/** Victories that turn the army back: this many, and one more for every so many levels of the alliance. */
export const LANTERN_WINS = 2;
export const LANTERN_WINS_PER_LEVELS = 3;
