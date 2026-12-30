import type { LessonPoints } from "./alliance-perks.ts";
import { ALLIANCE_LESSON_IDS, ALLIANCE_LESSON_LEVELS, ALLIANCE_LESSONS, FIRST_LESSON_BONUS, GIVE_COST_PER_LEVEL, GIVE_POINTS, LESSON_LEVEL_WITHOUT_ACADEMY, type AllianceStat } from "./data/alliance-lessons.ts";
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

/** The level a lesson may be studied to, with the academy at `academyLevel` (0: none stands). */
export const lessonTop = (academyLevel: number): number => Math.min(ALLIANCE_LESSON_LEVELS.length, LESSON_LEVEL_WITHOUT_ACADEMY + Math.max(0, Math.floor(academyLevel)));

/** Why nothing more can be given to a lesson now, or null: it is learned to the end, or the academy is too small for its next level. */
export const lessonBlock = (points: number, academyLevel: number): "lesson_done" | "alliance_academy" | null => {
  if (allianceLessonLeft(points) === null) return "lesson_done";
  return allianceLessonLevel(points) >= lessonTop(academyLevel) ? "alliance_academy" : null;
};

/** The points one giving adds: more for the lesson the leader marked. */
export const givePoints = (first: boolean): number => Math.round(GIVE_POINTS * (1 + (first ? FIRST_LESSON_BONUS : 0)));

/** What the lessons add to one of the alliance's own numbers. */
export const allianceStat = (stat: AllianceStat, lessons: LessonPoints): number =>
  ALLIANCE_LESSON_IDS.reduce((sum, id) => sum + (ALLIANCE_LESSONS[id].stat === stat ? ALLIANCE_LESSONS[id].perLevel * allianceLessonLevel(lessons[id] ?? 0) : 0), 0);
