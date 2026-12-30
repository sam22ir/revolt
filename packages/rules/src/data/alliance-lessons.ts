import type { LessonStat } from "./villages.ts";

/**
 * Alliance lessons (GDD §4.7): members give a little every day, and what the alliance learns counts for all of them. Names are the keys
 * `alliance.lesson.<id>` and `.does`. Every number is a placeholder.
 */
export const ALLIANCE_LESSON_IDS = ["swift_paths", "full_packs", "common_workshops", "herb_gardens", "many_hands", "one_voice"] as const;
export type AllianceLessonId = (typeof ALLIANCE_LESSON_IDS)[number];

export const isAllianceLessonId = (v: unknown): v is AllianceLessonId => ALLIANCE_LESSON_IDS.some((id) => id === v);

export interface AllianceLessonDef {
  readonly stat: LessonStat;
  readonly perLevel: number;
}

export const ALLIANCE_LESSONS: Readonly<Record<AllianceLessonId, AllianceLessonDef>> = {
  swift_paths: { stat: "march_speed", perLevel: 0.03 },
  full_packs: { stat: "carry", perLevel: 0.04 },
  common_workshops: { stat: "train_cost", perLevel: 0.03 },
  herb_gardens: { stat: "heal_cost", perLevel: 0.04 },
  many_hands: { stat: "help_time", perLevel: 0.1 },
  one_voice: { stat: "support_rate", perLevel: 0.05 },
};

/** The points in all that each level takes. */
export const ALLIANCE_LESSON_LEVELS: readonly number[] = [500, 1500, 4000, 9000, 18000];

/** A member gives this often a day, and each time adds this many points to the lesson and to the alliance's own level. */
export const GIVES_PER_DAY = 5;
export const GIVE_POINTS = 100;
export const GIVE_ALLIANCE_POINTS = 20;
/** What one giving costs, by the level of the giver's command post. */
export const GIVE_COST_PER_LEVEL = { food: 60, materiel: 60 } as const;
