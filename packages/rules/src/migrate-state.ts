import { START_STORY } from "./base-state.ts";
import { EMPTY_HERO_ROSTER } from "./hero-roster.ts";
import { START_LEVELS } from "./data/start.ts";
import { LEGACY_TROOP_IDS } from "./troop-id.ts";
import { migrateTroops, ZERO_TROOPS } from "./troops.ts";

const isRecord = (v: unknown): v is Record<string, unknown> => typeof v === "object" && v !== null && !Array.isArray(v);

/** Replaces `record[key]` with its infantry-only counts. */
const migrateTroopsField = (record: unknown, key: string): unknown =>
  isRecord(record) && key in record ? { ...record, [key]: migrateTroops(record[key]) } : record;

/** A training batch of a type that no longer exists trains the same number of infantry. */
const migrateTraining = (job: unknown): unknown =>
  isRecord(job) && LEGACY_TROOP_IDS.some((id) => id === job.troop) ? { ...job, troop: "infantry" } : job;

const migrateMarch = (march: unknown): unknown => {
  const m = migrateTroopsField(march, "troops");
  if (!isRecord(m) || !isRecord(m.outcome)) return m;
  const outcome = ["survivors", "wounded", "lost"].reduce<unknown>((o, key) => migrateTroopsField(o, key), m.outcome);
  return { ...m, outcome };
};

/**
 * Brings a stored or saved base from an older shape up to the current one, filling only
 * what is missing: M2-era bases have no barracks, troops, training, marches or hero hall; bases before the watchtower and
 * infirmary have neither, nor a healing batch. Troop counts from before the infantry-only change are folded into
 * infantry everywhere they appear (home, wounded, training, healing, marches and their outcomes). Runs
 * before `isBaseState`; anything it cannot recognise is returned unchanged for that check to refuse.
 */
export const migrateBaseState = (v: unknown): unknown => {
  if (!isRecord(v) || !isRecord(v.levels)) return v;
  return {
    ...v,
    levels: {
      ...v.levels,
      barracks: v.levels.barracks ?? START_LEVELS.barracks,
      hero_hall: v.levels.hero_hall ?? START_LEVELS.hero_hall,
      watchtower: v.levels.watchtower ?? START_LEVELS.watchtower,
      infirmary: v.levels.infirmary ?? START_LEVELS.infirmary,
      academy: v.levels.academy ?? START_LEVELS.academy,
    },
    heroes: v.heroes ?? EMPTY_HERO_ROSTER,
    story: v.story ?? START_STORY,
    troops: migrateTroops(v.troops ?? ZERO_TROOPS),
    wounded: migrateTroops(v.wounded ?? ZERO_TROOPS),
    training: v.training === undefined ? null : migrateTraining(v.training),
    healing: v.healing === undefined ? null : migrateTroopsField(v.healing, "troops"),
    marches: Array.isArray(v.marches) ? v.marches.map(migrateMarch) : (v.marches ?? []),
    villages: v.villages ?? {},
    lessonsTaught: v.lessonsTaught ?? [],
    lessons: v.lessons ?? [],
    study: v.study === undefined ? null : v.study,
  };
};
