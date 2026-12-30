import { START_STORY } from "./base-state.ts";
import { EMPTY_HERO_ROSTER } from "./hero-roster.ts";
import { DEVELOPED_LEVELS } from "./data/start.ts";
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

const isNum = (v: unknown): boolean => typeof v === "number";

/**
 * Resource records saved before water and fuel existed have only the first four ids: they get 0 of each new one, wherever they
 * sit in the state (stock, loot, aid costs), so older saves keep loading.
 */
export const fillResources = (v: unknown): unknown => {
  if (Array.isArray(v)) return v.map(fillResources);
  if (!isRecord(v)) return v;
  const out: Record<string, unknown> = {};
  for (const [k, x] of Object.entries(v)) out[k] = fillResources(x);
  if (isNum(out.food) && isNum(out.materiel) && isNum(out.funds) && isNum(out.support)) {
    if (out.water === undefined) out.water = 0;
    if (out.fuel === undefined) out.fuel = 0;
  }
  return out;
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
  return fillResources({
    ...v,
    levels: {
      ...v.levels,
      barracks: v.levels.barracks ?? DEVELOPED_LEVELS.barracks,
      hero_hall: v.levels.hero_hall ?? DEVELOPED_LEVELS.hero_hall,
      watchtower: v.levels.watchtower ?? DEVELOPED_LEVELS.watchtower,
      infirmary: v.levels.infirmary ?? DEVELOPED_LEVELS.infirmary,
      academy: v.levels.academy ?? DEVELOPED_LEVELS.academy,
      well: v.levels.well ?? DEVELOPED_LEVELS.well,
      oil_depot: v.levels.oil_depot ?? DEVELOPED_LEVELS.oil_depot,
    },
    heroes: v.heroes ?? EMPTY_HERO_ROSTER,
    story: v.story ?? START_STORY,
    troops: migrateTroops(v.troops ?? ZERO_TROOPS),
    wounded: migrateTroops(v.wounded ?? ZERO_TROOPS),
    training: v.training === undefined ? null : migrateTraining(v.training),
    healing: v.healing === undefined ? null : migrateTroopsField(v.healing, "troops"),
    marches: Array.isArray(v.marches) ? v.marches.map(migrateMarch) : (v.marches ?? []),
    // Fighters elsewhere: lent by friends, and camped in another land.
    ...(Array.isArray(v.guards) ? { guards: v.guards.map((g) => migrateTroopsField(g, "troops")) } : {}),
    ...(v.expedition === undefined ? {} : { expedition: migrateTroopsField(v.expedition, "troops") }),
    villages: v.villages ?? {},
    lessonsTaught: v.lessonsTaught ?? [],
    lessons: v.lessons ?? [],
    study: v.study === undefined ? null : v.study,
  });
};
