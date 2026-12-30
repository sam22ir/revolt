import type { Reward } from "../reward.ts";

/** What members do for each other (GDD §4.7): parcels, fighters lent, chests after a win, and the computer-run companions. Placeholders. */

/** What a member may send away in a day, and take in, per level of their own command post (food, materiel and funds together). */
export const SEND_PER_LEVEL = 500;
export const TAKE_PER_LEVEL = 1500;

/** Fighters lent to a friend's camp stay this long, then walk home. A camp takes this many parties at once. */
export const GUARD_STAY_MS = 8 * 60 * 60_000;
export const GUARDS_PER_CAMP = 4;

/** A chest for every member when one of them wins: at a post of at least this level alone, or any rally. */
export const CHEST_FROM_LEVEL = 5;
export const CHEST_KEPT_MS = 24 * 60 * 60_000;
/** Chests one member opens in a day. */
export const CHESTS_PER_DAY = 10;

export const CHEST_KINDS = ["post", "rally", "fortress", "lantern"] as const;
export type ChestKind = (typeof CHEST_KINDS)[number];

/** What is in a chest for a win of `kind` over a target of `level`. */
export const chestFor = (kind: ChestKind, level: number): Reward => {
  if (kind === "fortress") return { resources: { food: 800, materiel: 800, funds: 600 }, items: { any_60: 1, any_15: 2 } };
  if (kind === "lantern") return { resources: { food: 150 * level, materiel: 150 * level, funds: 100 * level }, items: { any_15: 1 } };
  const n = Math.max(1, Math.floor(level));
  return { resources: { food: 40 * n, materiel: 40 * n, funds: 25 * n }, items: kind === "rally" || n >= 10 ? { any_15: 1 } : { any_5: 1 } };
};

/** An alliance with fewer real members than this is joined by computer-run camps: always marked, never more than the second number. */
export const COMPANIONS_UP_TO = 5;
export const COMPANIONS_MAX = 4;
