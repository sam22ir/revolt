import type { Reward } from "../reward.ts";

/**
 * Gifts (GDD §4.13): one a day, a crate from the villages every few hours, and parcels from those the player helped. All free, and where the
 * speed-ups come from. Every reward fills storage only up to its cap.
 */

const res = (food: number, materiel: number, funds: number): NonNullable<Reward["resources"]> => ({ food, materiel, funds });

/** The gift of each day, seven in a row and then again. A day missed is not lost: the next gift waits. */
export const DAILY_GIFTS: readonly Reward[] = [
  { resources: res(400, 400, 300), items: { any_5: 3 } },
  { items: { build_15: 3, any_5: 2 } },
  { resources: res(600, 600, 400), items: { train_15: 2 } },
  { items: { any_15: 4, heal_15: 2 } },
  { resources: res(900, 900, 700), items: { build_60: 1 } },
  { shards: 4, items: { any_60: 1, study_15: 2 } },
  { resources: { ...res(2000, 2000, 1500), support: 60 }, shards: 8, items: { any_180: 1, any_60: 2, build_60: 2, march_half: 1 } },
];

/** How long the villages take to fill the next crate. */
export const CRATE_EVERY_MS = 4 * 60 * 60_000;

/** What the crates hold, one after the other and then again. */
export const CRATES: readonly Reward[] = [
  { resources: res(300, 200, 100), items: { any_5: 2 } },
  { items: { build_5: 3, train_5: 2 } },
  { resources: res(200, 300, 200), items: { any_15: 1 } },
  { shards: 1, items: { heal_5: 2, any_5: 1 } },
  { resources: res(400, 400, 300), items: { build_15: 2 } },
  { items: { any_60: 1, study_15: 1 } },
];

/** What a player finds on the first visit: a parcel to start with, old players too. */
export const WELCOME_PARCEL: Reward = { resources: res(500, 500, 400), items: { any_5: 5, any_15: 3, build_15: 3, train_15: 2, any_60: 1 } };

/** Where a parcel comes from: the camp's own welcome, a neighbour who was helped, a fortress taken together, or a member of the alliance. */
export const PARCEL_FROM = ["welcome", "neighbour", "fortress", "member"] as const;
export type ParcelFrom = (typeof PARCEL_FROM)[number];

/** Parcels kept unopened; the oldest makes room for a new one. */
export const MAX_PARCELS = 20;

/** A neighbour's thanks for beating back raiders of `level`. */
export const thanksFor = (level: number): Reward => ({
  resources: res(150 * level, 150 * level, 100 * level),
  ...(level >= 5 ? { shards: 1 + Math.floor(level / 5) } : {}),
  items: level >= 11 ? { any_60: 2, build_60: 1 } : level >= 6 ? { any_15: 2, any_60: 1 } : level >= 3 ? { any_15: 2, train_5: 2 } : { any_5: 3, build_5: 1 },
});

/** For everyone who marched on a region's fortress and won. */
export const FORTRESS_PARCEL: Reward = { resources: res(2500, 2500, 2000), shards: 6, items: { any_180: 1, any_60: 2, train_60: 2, heal_60: 2, march_half: 1 } };
