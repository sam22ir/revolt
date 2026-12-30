import { ALLIANCE_LESSON_LEVELS, GIVE_COST_PER_LEVEL } from "./data/alliance-lessons.ts";
import { ZERO_RESOURCES, type Resources } from "./resources.ts";

/** The level a lesson has reached with `points` given: 0 to 5. */
export const allianceLessonLevel = (points: number): number => ALLIANCE_LESSON_LEVELS.filter((p) => points >= p).length;

/** Points still missing to the next level, or null when the lesson is learned to the end. */
export const allianceLessonLeft = (points: number): number | null => {
  const next = ALLIANCE_LESSON_LEVELS[allianceLessonLevel(points)];
  return next === undefined ? null : next - Math.max(0, points);
};

/** What one giving costs a member whose command post is at `hqLevel`. */
export const giveCost = (hqLevel: number): Resources => {
  const n = Math.max(1, Math.floor(hqLevel));
  return { ...ZERO_RESOURCES, food: GIVE_COST_PER_LEVEL.food * n, materiel: GIVE_COST_PER_LEVEL.materiel * n };
};
