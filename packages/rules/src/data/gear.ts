import type { HeroStat } from "./heroes.ts";

/**
 * What a hero wears (GDD §4.4): five places, five grades. Pieces are found in battle, never bought; three of a kind are sewn into one of the
 * next grade. Every number is a placeholder.
 */
export const GEAR_SLOTS = ["dagger", "cloak", "boots", "satchel", "compass"] as const;
export type GearSlot = (typeof GEAR_SLOTS)[number];

export const MAX_GEAR_GRADE = 5;
/** Pieces of one kind and grade that make one of the next. */
export const GEAR_MERGE = 3;

/** What a piece adds to a march its wearer goes on, by grade: a dagger to attack, a compass to who finds the way home. */
export const GEAR_EFFECT: Readonly<Record<GearSlot, { readonly stat: HeroStat; readonly values: readonly [number, number, number, number, number] }>> = {
  dagger: { stat: "attack", values: [0.02, 0.04, 0.07, 0.11, 0.16] },
  cloak: { stat: "defense", values: [0.015, 0.03, 0.05, 0.08, 0.12] },
  boots: { stat: "speed", values: [0.04, 0.08, 0.13, 0.19, 0.26] },
  satchel: { stat: "carry", values: [0.05, 0.1, 0.17, 0.25, 0.35] },
  compass: { stat: "care", values: [0.05, 0.1, 0.16, 0.23, 0.32] },
};

/** Chance (percent) that a victory over a target leaves a piece behind; a garrison always does. */
export const GEAR_CHANCE = 30;
/** From which target level a find is this grade, and the chance (percent) that it is one grade better. */
export const GEAR_GRADE_FROM: readonly { readonly level: number; readonly grade: number; readonly better: number }[] = [
  { level: 11, grade: 2, better: 30 },
  { level: 6, grade: 1, better: 30 },
  { level: 1, grade: 1, better: 5 },
];
