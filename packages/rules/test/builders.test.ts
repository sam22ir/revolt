import { describe, expect, test } from "vitest";
import {
  advance,
  builderCount,
  freeBuilder,
  helpableJob,
  isBaseState,
  isUpgrading,
  NO_WORLD,
  reduceJob,
  SECOND_BUILDER_HQ,
  speedUp,
  startUpgrade,
  upgradeJobs,
  type BaseState,
  type BuildingId,
} from "../src/index.ts";
import { base, DAY, MIN, SEC, T0 } from "./helpers.ts";

const at = (hq: number): BaseState =>
  base({ levels: { ...base().levels, hq }, resources: { food: 8000, materiel: 8000, funds: 8000, support: 1000, water: 0, fuel: 0 } });
const begin = (s: BaseState, b: BuildingId, now = T0): BaseState => {
  const r = startUpgrade(s, b, now, NO_WORLD);
  if (!r.ok) throw new Error(r.reason);
  return r.state;
};

describe("two teams of builders", () => {
  test("the second comes with the command post's level, not before", () => {
    expect(builderCount(at(SECOND_BUILDER_HQ - 1))).toBe(1);
    expect(builderCount(at(SECOND_BUILDER_HQ))).toBe(2);
    expect(startUpgrade(begin(at(3), "farm"), "armory", T0, NO_WORLD)).toMatchObject({ ok: false, reason: "queue_busy" });
  });

  test("each takes one building, the same building never twice, and a third waits", () => {
    const two = begin(begin(at(4), "farm"), "armory");
    expect(upgradeJobs(two).map((j) => j.building)).toEqual(["farm", "armory"]);
    expect(freeBuilder(two)).toBeNull();
    expect(startUpgrade(two, "treasury", T0, NO_WORLD)).toMatchObject({ ok: false, reason: "queue_busy" });
    const one = begin(at(4), "farm");
    expect(freeBuilder(one)).toBe(2);
    expect(isUpgrading(one, "farm")).toBe(true);
    expect(startUpgrade(one, "farm", T0, NO_WORLD)).toMatchObject({ ok: false, reason: "queue_busy" });
  });

  test("they finish each in its own time, also after a long absence, and the free team takes the next job", () => {
    const two = begin(begin(at(4), "barracks"), "farm"); // 60 s and 30 s
    const mid = advance(two, T0 + 31 * SEC, NO_WORLD);
    expect([mid.levels.farm, mid.levels.barracks]).toEqual([2, 1]);
    expect(upgradeJobs(mid).map((j) => j.building)).toEqual(["barracks"]);
    expect(freeBuilder(mid)).toBe(2);
    const done = advance(two, T0 + 300 * DAY, NO_WORLD);
    expect([done.levels.farm, done.levels.barracks]).toEqual([2, 2]);
    expect(upgradeJobs(done)).toEqual([]);
    expect(advance(done, T0, NO_WORLD).levels).toEqual(done.levels);
  });

  test("production uses the new level from the moment the second team is done", () => {
    const two = begin(begin(at(4), "barracks"), "farm");
    const food = (s: BaseState): number => s.resources.food;
    const step = advance(two, T0 + 30 * SEC, NO_WORLD);
    expect(food(advance(step, T0 + 60 * SEC, NO_WORLD)) - food(step)).toBeCloseTo((180 / 3600) * 30, 5);
  });

  test("help and speed-ups work on either team's job, and never on the command post", () => {
    const two = begin(begin(at(4), "farm"), "hq");
    expect(helpableJob(two, "upgrade2", T0)?.endsAt).toBe(T0 + 3600 * SEC);
    const helped = reduceJob(two, "upgrade2", MIN, T0);
    expect(helped.changed).toBe(true);
    expect(helped.state.queue2?.endsAt).toBe(T0 + 3540 * SEC);
    expect(helped.state.queue).toEqual(two.queue);
    expect(speedUp(two, "upgrade2", 1, 5, 0, T0, NO_WORLD)).toMatchObject({ ok: false, reason: "hq_job" });
    const other = begin(begin(at(4), "farm"), "barracks");
    expect(speedUp(other, "upgrade2", 1, 5, 0, T0, NO_WORLD)).toMatchObject({ ok: true, tokensUsed: 1, appliedMs: 60 * SEC });
  });

  test("a base saved before the second team loads as it was", () => {
    expect(isBaseState(base())).toBe(true);
    expect(isBaseState({ ...base(), queue2: null })).toBe(true);
    expect(isBaseState({ ...base(), queue2: { building: "farm" } })).toBe(false);
  });
});
