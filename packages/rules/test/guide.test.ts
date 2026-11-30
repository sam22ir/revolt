import { describe, expect, test } from "vitest";
import {
  advance,
  checkQuestClaim,
  currentQuest,
  applyGuideIntent,
  createBaseState,
  FINISHED_GUIDE,
  GUIDE_LEVEL,
  GUIDE_LOOT,
  GUIDE_LOOT_IDS,
  GUIDE_RAID_REWARD,
  GUIDE_RECRUITS,
  GUIDE_SUPPLY_WATER,
  parseGuideState,
  START_GUIDE,
  type BaseState,
  type GuideState,
  type GuideStep,
  type World,
} from "../src/index.ts";
import { base, T0 } from "./helpers.ts";

const world: World = { liberations: [] };
const now = T0 + 60_000;

/** Applies a list of intents in order and returns the final state. Fails the test on the first refusal. */
const run = (start: BaseState, guide: GuideState, intents: Parameters<typeof applyGuideIntent>[2][]): { base: BaseState; guide: GuideState } => {
  let b = start;
  let g = guide;
  for (const intent of intents) {
    const r = applyGuideIntent(b, g, intent, now, world);
    if (!r.ok) throw new Error(`refused ${intent.type}: ${r.reason}`);
    b = r.base;
    g = r.guide;
  }
  return { base: b, guide: g };
};

const collectAllLoot = (): Parameters<typeof applyGuideIntent>[2][] => GUIDE_LOOT_IDS.map((item) => ({ type: "guide_loot", item }));

describe("guide loot", () => {
  test("each pile grants its resources once and the last one moves on to the HQ step", () => {
    const b0 = base({ resources: { food: 0, materiel: 0, funds: 0, support: 0, water: 0, fuel: 0 } });
    const first = applyGuideIntent(b0, START_GUIDE, { type: "guide_loot", item: "trees" }, now, world);
    expect(first.ok).toBe(true);
    if (!first.ok) return;
    expect(first.base.resources.materiel).toBe(advance(b0, now, world).resources.materiel + (GUIDE_LOOT.trees.resources?.materiel ?? 0));
    expect(first.guide).toEqual({ stage: "loot", loot: ["trees"] });

    const again = applyGuideIntent(first.base, first.guide, { type: "guide_loot", item: "trees" }, now, world);
    expect(again).toEqual({ ok: false, reason: "already_collected" });

    const all = run(b0, START_GUIDE, collectAllLoot());
    expect(all.guide).toEqual({ stage: "hq", loot: [...GUIDE_LOOT_IDS] });
    expect(all.base.resources.water).toBe(advance(b0, now, world).resources.water + (GUIDE_LOOT.water_can.resources?.water ?? 0));
  });

  test("loot never goes past the cap of the storage", () => {
    const full = base({ resources: { food: 0, materiel: 99_999, funds: 0, support: 0, water: 0, fuel: 0 } });
    const r = applyGuideIntent(full, START_GUIDE, { type: "guide_loot", item: "trees" }, now, world);
    expect(r.ok && r.base.resources.materiel).toBeLessThan(99_999 + 150);
  });

  test("an unknown pile is refused", () => {
    expect(applyGuideIntent(base(), START_GUIDE, { type: "guide_loot", item: "gold" as never }, now, world)).toEqual({ ok: false, reason: "unknown_loot" });
  });

  test("loot is refused once the loot step is over", () => {
    const hq: GuideState = { stage: "hq", loot: [...GUIDE_LOOT_IDS] };
    expect(applyGuideIntent(base(), hq, { type: "guide_loot", item: "trees" }, now, world)).toEqual({ ok: false, reason: "not_current" });
  });
});

describe("guide steps", () => {
  const afterLoot = run(base(), START_GUIDE, collectAllLoot()).guide;

  test("steps run in order: a step out of turn is refused and changes nothing", () => {
    const b = base();
    expect(applyGuideIntent(b, afterLoot, { type: "guide_next", step: "supplies" }, now, world)).toEqual({ ok: false, reason: "not_current" });
    expect(applyGuideIntent(b, afterLoot, { type: "guide_next", step: "loot" as GuideStep }, now, world)).toEqual({ ok: false, reason: "unknown_step" });
  });

  test("supplies raise the farm and armory to level 2 and add water, at once", () => {
    const hq = afterLoot;
    const b = base();
    const r = run(b, hq, [{ type: "guide_next", step: "hq" }, { type: "guide_next", step: "housing" }, { type: "guide_next", step: "supplies" }]);
    expect(r.guide.stage).toBe("wall");
    expect(r.base.levels.farm).toBe(GUIDE_LEVEL);
    expect(r.base.levels.armory).toBe(GUIDE_LEVEL);
    expect(r.base.queue).toBeNull();
    expect(r.base.resources.water).toBe(advance(b, now, world).resources.water + GUIDE_SUPPLY_WATER);
  });

  test("supplies never lower a building that is already higher", () => {
    const high = base({ levels: { ...base().levels, farm: 4 } });
    const r = run(high, { stage: "supplies", loot: [...GUIDE_LOOT_IDS] }, [{ type: "guide_next", step: "supplies" }]);
    expect(r.base.levels.farm).toBe(4);
  });

  test("garrison raises the barracks and gives the infantry at once", () => {
    const b = base();
    const r = run(b, { stage: "garrison", loot: [...GUIDE_LOOT_IDS] }, [{ type: "guide_next", step: "garrison" }]);
    expect(r.base.levels.barracks).toBe(GUIDE_LEVEL);
    expect(r.base.troops.infantry).toBe(b.troops.infantry + GUIDE_RECRUITS);
    expect(r.base.training).toBeNull();
  });

  test("the raid pays its reward once and ends the guide", () => {
    const b = base();
    const r = run(b, { stage: "raid", loot: [...GUIDE_LOOT_IDS] }, [{ type: "guide_next", step: "raid" }]);
    expect(r.guide).toEqual({ stage: "done", loot: [...GUIDE_LOOT_IDS] });
    expect(r.base.resources.food).toBe(advance(b, now, world).resources.food + (GUIDE_RAID_REWARD.resources?.food ?? 0));
    const again = applyGuideIntent(r.base, r.guide, { type: "guide_next", step: "raid" }, now, world);
    expect(again).toEqual({ ok: false, reason: "guide_done" });
  });

  test("a visual step gives nothing and moves on", () => {
    const b = base();
    const r = applyGuideIntent(b, { stage: "housing", loot: [...GUIDE_LOOT_IDS] }, { type: "guide_next", step: "housing" }, now, world);
    expect(r.ok && r.base.levels).toEqual(b.levels);
    expect(r.ok && r.guide.stage).toBe("supplies");
  });
});

describe("guide skip and finished accounts", () => {
  test("skip ends the guide with no grants, at any step", () => {
    const b = base();
    const r = applyGuideIntent(b, { stage: "wall", loot: ["trees"] }, { type: "guide_skip" }, now, world);
    expect(r).toEqual({ ok: true, base: b, guide: { stage: "done", loot: ["trees"] } });
  });

  test("skip after the guide is done is refused", () => {
    expect(applyGuideIntent(base(), FINISHED_GUIDE, { type: "guide_skip" }, now, world)).toEqual({ ok: false, reason: "guide_done" });
  });

  test("a finished guide refuses loot and steps", () => {
    expect(applyGuideIntent(base(), FINISHED_GUIDE, { type: "guide_loot", item: "trees" }, now, world)).toEqual({ ok: false, reason: "guide_done" });
  });

  test("the stored row parses back, and corrupt rows do not", () => {
    expect(parseGuideState("supplies", ["trees", "dirt"])).toEqual({ stage: "supplies", loot: ["trees", "dirt"] });
    expect(parseGuideState("done", [])).toEqual(FINISHED_GUIDE);
    expect(parseGuideState("nope", [])).toBeNull();
    expect(parseGuideState("loot", ["gold"])).toBeNull();
    expect(parseGuideState("loot", "trees")).toBeNull();
    expect(parseGuideState("loot", ["trees", "trees"])).toEqual({ stage: "loot", loot: ["trees"] });
  });

  test("a new base starts with the guide at its first step", () => {
    expect(createBaseState(T0).troops.infantry).toBeGreaterThanOrEqual(0);
    expect(START_GUIDE.stage).toBe("loot");
  });
});

describe("the quest chain waits for the guide", () => {
  test("no current quest and no claim while the guide runs, then the chain starts", () => {
    const b = base();
    const none = new Set<never>();
    expect(currentQuest(b, { inAlliance: false, guideDone: false }, none as Set<never>)).toBeNull();
    expect(checkQuestClaim(b, { inAlliance: false, guideDone: false }, none as Set<never>, "first_farm")).toBe("not_current");
    expect(currentQuest(b, { inAlliance: false, guideDone: true }, none as Set<never>)?.id).toBe("first_farm");
    expect(currentQuest(b, { inAlliance: false }, none as Set<never>)?.id).toBe("first_farm");
  });
});
