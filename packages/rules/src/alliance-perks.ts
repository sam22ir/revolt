import type { AllianceBuildSite } from "./alliance-build.ts";
import { siteLevel } from "./alliance-site.ts";
import { ALLIANCE_LESSONS, ALLIANCE_LESSON_IDS, isAllianceStat, type AllianceLessonId } from "./data/alliance-lessons.ts";
import { ALLIANCE_BUILDINGS } from "./data/alliance-buildings.ts";
import { LESSON_STATS } from "./data/villages.ts";
import { allianceLessonLevel } from "./alliance-lessons.ts";

/**
 * What an alliance gives each of its members: everything a village's lesson can change, `defence` (the camp's cover against a sweep)
 * and `rally_force` (how much harder a rally hits). The server keeps a copy on every member's base, so the same rules read them all.
 */
export const PERK_STATS = [...LESSON_STATS, "defence", "rally_force"] as const;
export type PerkStat = (typeof PERK_STATS)[number];

export type AlliancePerks = Readonly<Partial<Record<PerkStat, number>>>;

export const isPerkStat = (v: unknown): v is PerkStat => PERK_STATS.some((s) => s === v);

/** Points given to each alliance lesson so far; a lesson nobody gave to is absent. */
export type LessonPoints = Readonly<Partial<Record<AllianceLessonId, number>>>;

const round = (n: number): number => Math.round(n * 1e4) / 1e4;

/** What the finished buildings and the lessons add up to. Only what is above zero is named, in a fixed order. */
export const alliancePerks = (builds: readonly Pick<AllianceBuildSite, "building" | "level" | "completedAt">[], lessons: LessonPoints): AlliancePerks => {
  const sum: Partial<Record<PerkStat, number>> = {};
  const add = (stat: PerkStat, value: number): void => {
    if (value > 0) sum[stat] = round((sum[stat] ?? 0) + value);
  };
  for (const b of builds) {
    const { perk } = ALLIANCE_BUILDINGS[b.building];
    if (perk !== null) add(perk.stat, perk.values[siteLevel(b) - 1] ?? 0);
  }
  for (const id of ALLIANCE_LESSON_IDS) {
    const { stat, perLevel } = ALLIANCE_LESSONS[id];
    if (!isAllianceStat(stat)) add(stat, perLevel * allianceLessonLevel(lessons[id] ?? 0));
  }
  return Object.fromEntries(PERK_STATS.filter((s) => sum[s] !== undefined).map((s) => [s, sum[s]])) as AlliancePerks;
};

/** Whether two sets of perks are the same, so a base is only written when something changed. */
export const samePerks = (a: AlliancePerks | undefined, b: AlliancePerks | undefined): boolean => PERK_STATS.every((s) => (a?.[s] ?? 0) === (b?.[s] ?? 0));
