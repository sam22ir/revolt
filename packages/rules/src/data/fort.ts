import type { Reward } from "../reward.ts";

/**
 * The great fort: every week an alliance has one big fort to bring down together. Each victory of a member over a colonial target
 * wears it down; when a part falls, every member who helped is paid. Nobody marches on it, so no one is left out for being weak.
 */
export const FORT_PART_IDS = ["wire", "gate", "tower"] as const;
export type FortPartId = (typeof FORT_PART_IDS)[number];

export const isFortPartId = (v: unknown): v is FortPartId => FORT_PART_IDS.some((id) => id === v);

/** Damage of one victory: per level of the target, and more when the tactic was the right one. */
export const FORT_DAMAGE_PER_LEVEL = 10;
export const FORT_STRONG_TACTIC_BONUS = 1.5;

/** The total damage at which each part falls, and what each member who helped then gets. */
export const FORT_PARTS: Readonly<Record<FortPartId, { readonly at: number; readonly reward: Reward }>> = {
  wire: { at: 300, reward: { resources: { food: 600, materiel: 600, funds: 400 }, items: { any_15: 1, any_5: 1 } } },
  gate: { at: 1000, reward: { resources: { food: 1200, materiel: 1200, funds: 900 }, shards: 4, items: { any_15: 2, any_5: 2 } } },
  tower: { at: 2500, reward: { resources: { food: 2500, materiel: 2500, funds: 2000, support: 100 }, shards: 10, items: { any_60: 2, any_15: 2 } } },
};
