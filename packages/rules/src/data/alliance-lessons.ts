import type { LessonStat } from "./villages.ts";

/**
 * Alliance lessons (GDD §4.7), studied in the academy: members give a little every day, and what the alliance learns counts for all of
 * them. Names are the keys `alliance.lesson.<id>` and `.does`. Every number is a placeholder.
 */
export const ALLIANCE_LESSON_IDS = [
  "open_tents", "herb_gardens", "many_hands", "one_voice",
  "far_lights", "sure_masons",
  "great_columns", "swift_paths", "full_packs", "common_workshops",
] as const;
export type AllianceLessonId = (typeof ALLIANCE_LESSON_IDS)[number];

export const isAllianceLessonId = (v: unknown): v is AllianceLessonId => ALLIANCE_LESSON_IDS.some((id) => id === v);

/** What a lesson changes for the alliance as a whole, not for each camp: places for members, lantern posts, building time, places in a rally. */
export const ALLIANCE_STATS = ["members", "lanterns", "build_time", "rally_size"] as const;
export type AllianceStat = (typeof ALLIANCE_STATS)[number];
export const isAllianceStat = (v: unknown): v is AllianceStat => ALLIANCE_STATS.some((s) => s === v);

/** The academy's three rooms. */
export const LESSON_BRANCHES = ["people", "ground", "war"] as const;
export type LessonBranch = (typeof LESSON_BRANCHES)[number];

export interface AllianceLessonDef {
  readonly branch: LessonBranch;
  readonly stat: LessonStat | AllianceStat;
  readonly perLevel: number;
}

export const ALLIANCE_LESSONS: Readonly<Record<AllianceLessonId, AllianceLessonDef>> = {
  open_tents: { branch: "people", stat: "members", perLevel: 5 },
  herb_gardens: { branch: "people", stat: "heal_cost", perLevel: 0.04 },
  many_hands: { branch: "people", stat: "help_time", perLevel: 0.1 },
  one_voice: { branch: "people", stat: "support_rate", perLevel: 0.05 },
  far_lights: { branch: "ground", stat: "lanterns", perLevel: 1 },
  sure_masons: { branch: "ground", stat: "build_time", perLevel: 0.08 },
  great_columns: { branch: "war", stat: "rally_size", perLevel: 2 },
  swift_paths: { branch: "war", stat: "march_speed", perLevel: 0.03 },
  full_packs: { branch: "war", stat: "carry", perLevel: 0.04 },
  common_workshops: { branch: "war", stat: "train_cost", perLevel: 0.03 },
};

/** The points in all that each level takes. */
export const ALLIANCE_LESSON_LEVELS: readonly number[] = [500, 1500, 4000, 9000, 18000];

/** Without an academy a lesson goes no further than this; each level of the academy opens one more. What is learned already stays. */
export const LESSON_LEVEL_WITHOUT_ACADEMY = 1;

/** A member gives this often a day, and each time adds this many points to the lesson and to the alliance's own level. */
export const GIVES_PER_DAY = 5;
export const GIVE_POINTS = 100;
export const GIVE_ALLIANCE_POINTS = 20;
/** The lesson the leader marked as first gains this much more from every giving. */
export const FIRST_LESSON_BONUS = 0.2;
/** What one giving costs, by the level of the giver's command post. */
export const GIVE_COST_PER_LEVEL = { food: 60, materiel: 60 } as const;
