import type { JobKind } from "../jobs.ts";

/**
 * Things a player keeps in the bag (GDD §4.13). For now they are all speed-ups: each takes its minutes off one running job, of its own
 * kind or, for `any`, of every kind. They come from gifts, missions, victories and events, never from the store (the store's own speed-up
 * token keeps its daily limit, GDD §8). Names are i18n keys `item.<kind>`.
 */
export const SPEED_KINDS = ["any", "build", "train", "heal", "study", "march"] as const;
export type SpeedKind = (typeof SPEED_KINDS)[number];

export interface SpeedItemDef {
  readonly kind: SpeedKind;
  /** The minutes it takes off a job; 0 for one that takes a share instead. */
  readonly minutes: number;
  /** The share of the way still ahead that it takes off a march. */
  readonly share?: number;
}

/** The one thing that hurries a march (src/march-orders.ts). Few are to be had: it can save a fight. */
export const MARCH_ITEM = "march_half";
export const MARCH_ITEM_SHARE = 0.5;

export const ITEM_IDS = [
  "any_1", "any_5", "any_15", "any_60", "any_180", "any_480",
  "build_5", "build_15", "build_60", "build_180",
  "train_5", "train_15", "train_60",
  "heal_5", "heal_15", "heal_60",
  "study_15", "study_60",
  MARCH_ITEM,
] as const;
export type ItemId = (typeof ITEM_IDS)[number];

const def = (id: ItemId): SpeedItemDef => {
  if (id === MARCH_ITEM) return { kind: "march", minutes: 0, share: MARCH_ITEM_SHARE };
  const [kind, minutes] = id.split("_") as [SpeedKind, string];
  return { kind, minutes: Number(minutes) };
};

export const ITEMS = Object.fromEntries(ITEM_IDS.map((id) => [id, def(id)])) as Readonly<Record<ItemId, SpeedItemDef>>;

export const isItemId = (v: unknown): v is ItemId => ITEM_IDS.some((id) => id === v);

/** The jobs each kind of speed-up works on. */
export const SPEED_WORKS_ON: Readonly<Record<SpeedKind, readonly JobKind[]>> = {
  any: ["upgrade", "upgrade2", "training", "healing", "study"],
  build: ["upgrade", "upgrade2"],
  train: ["training"],
  heal: ["healing"],
  study: ["study"],
  march: [],
};

/** Most of one item a player holds. */
export const MAX_ITEM_HELD = 999;
