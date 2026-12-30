import type { Reward } from "../reward.ts";

/**
 * The weekly contest of the alliances (GDD §4.7): who did the great fort of the week the most harm. They race, they never fight each other.
 * Only the best CONTEST_COUNTED members of each count, so a small alliance that works can win.
 */
export const CONTEST_COUNTED = 10;
/** An alliance is in the contest from this many points. */
export const CONTEST_LEAST = 300;
export const CONTEST_SHOWN = 10;
/** The prize of every member who took part, by the place of their alliance; the last one is for all the others. */
export const CONTEST_PRIZES: readonly Reward[] = [
  { resources: { food: 4000, materiel: 4000, funds: 4000 }, shards: 10, items: { any_60: 3, any_15: 2 } },
  { resources: { food: 3000, materiel: 3000, funds: 3000 }, shards: 6, items: { any_60: 2, any_15: 2 } },
  { resources: { food: 2000, materiel: 2000, funds: 2000 }, shards: 4, items: { any_60: 1, any_15: 2 } },
  { resources: { food: 800, materiel: 800, funds: 800 }, items: { any_15: 1 } },
];
