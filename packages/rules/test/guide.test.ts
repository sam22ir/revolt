import { describe, expect, test } from "vitest";
import {
  advance,
  applyGuideIntent,
  checkQuestClaim,
  createBaseState,
  createNewBaseState,
  currentQuest,
  FINISHED_GUIDE,
  guideRaid,
  GUIDE_BUILDS,
  GUIDE_COST,
  GUIDE_LOOT,
  GUIDE_LOOT_IDS,
  GUIDE_RAID_REWARD,
  GUIDE_RECRUITS,
  NO_WORLD,
  parseGuideState,
  START_GUIDE,
  startTraining,
  startUpgrade,
  watchtowerDefence,
  type BaseState,
  type BuildingId,
  type GuideIntent,
  type GuideState,
  type GuideStep,
  type World,
} from "../src/index.ts";
import { base, T0 } from "./helpers.ts";

const world: World = { liberations: [] };
const now = T0 + 60_000;
const ALL_LOOT = GUIDE_LOOT_IDS.slice();

/** Applies intents in order and returns the final state. Fails the test on the first refusal. */
const run = (start: BaseState, guide: GuideState, intents: GuideIntent[], at = now): { base: BaseState; guide: GuideState } => {
  let b = start;
  let g = guide;
  for (const intent of intents) {
    const r = applyGuideIntent(b, g, intent, at, world);
    if (!r.ok) throw new Error(`refused ${intent.type}: ${r.reason}`);
    b = r.base;
    g = r.guide;
  }
  return { base: b, guide: g };
};

const lootAll = (): GuideIntent[] => GUIDE_LOOT_IDS.map((item) => ({ type: "guide_loot", item }));
const fresh = (): BaseState => createNewBaseState(T0);
/** A base as if the given buildings were built to level 1 (and the rest left as they are). */
const built = (...ids: BuildingId[]): BaseState => {
  const levels = { ...fresh().levels };
  for (const id of ids) levels[id] = 1;
  return { ...fresh(), levels };
};

describe("guide loot", () => {
  test("the three piles pay exactly the opening's cost: crates materiel, sacks food, strongbox funds", () => {
    const b0 = fresh();
    const r = run(b0, START_GUIDE, lootAll());
    expect(r.guide).toEqual({ stage: "hq", loot: [...GUIDE_LOOT_IDS] });
    expect(r.base.resources).toEqual({ food: GUIDE_COST.food, materiel: GUIDE_COST.materiel, funds: GUIDE_COST.funds, support: 0, water: 0, fuel: 0 });
    expect(GUIDE_LOOT.crates.resources?.materiel).toBe(GUIDE_COST.materiel);
    expect(GUIDE_LOOT.sacks.resources?.food).toBe(GUIDE_COST.food);
    expect(GUIDE_LOOT.strongbox.resources?.funds).toBe(GUIDE_COST.funds);
    expect(GUIDE_LOOT_IDS).toEqual(["crates", "sacks", "strongbox"]);
  });

  test("the opening's cost is the first-build costs of the six buildings plus ten infantry", () => {
    expect(GUIDE_BUILDS).toEqual(["hq", "farm", "armory", "barracks", "watchtower"]);
    // The well's 0→1 cost (30 materiel, 40 funds) is left out: it is built later, in the modern era.
    expect(GUIDE_COST).toEqual({ food: 330, materiel: 330, funds: 250, support: 0, water: 0, fuel: 0 });
    expect(GUIDE_RECRUITS).toBe(10);
  });

  test("each pile is collected once; a second try is refused and changes nothing", () => {
    const first = applyGuideIntent(fresh(), START_GUIDE, { type: "guide_loot", item: "crates" }, now, world);
    expect(first.ok).toBe(true);
    if (!first.ok) return;
    expect(first.guide).toEqual({ stage: "loot", loot: ["crates"] });
    expect(applyGuideIntent(first.base, first.guide, { type: "guide_loot", item: "crates" }, now, world)).toEqual({ ok: false, reason: "already_collected" });
  });

  test("loot never goes past the storage cap", () => {
    const nearFull = base({ resources: { food: 0, materiel: 3490, funds: 0, support: 0, water: 0, fuel: 0 } });
    const r = applyGuideIntent(nearFull, START_GUIDE, { type: "guide_loot", item: "crates" }, now, world);
    expect(r.ok && r.base.resources.materiel).toBe(3500); // HQ level 2 cap (helpers base)
  });

  test("an unknown pile is refused, and loot is refused once the loot step is over", () => {
    expect(applyGuideIntent(fresh(), START_GUIDE, { type: "guide_loot", item: "trees" as never }, now, world)).toEqual({ ok: false, reason: "unknown_loot" });
    const hq: GuideState = { stage: "hq", loot: [...ALL_LOOT] };
    expect(applyGuideIntent(fresh(), hq, { type: "guide_loot", item: "crates" }, now, world)).toEqual({ ok: false, reason: "not_current" });
  });
});

describe("guide steps check the base, they grant nothing", () => {
  const afterLoot: GuideState = { stage: "hq", loot: [...ALL_LOOT] };

  test("a step is refused until the base meets it, and nothing changes", () => {
    const b = fresh();
    expect(applyGuideIntent(b, afterLoot, { type: "guide_next", step: "hq" }, now, world)).toEqual({ ok: false, reason: "requirement_unmet" });
    const r = applyGuideIntent(built("hq"), afterLoot, { type: "guide_next", step: "hq" }, now, world);
    expect(r.ok && r.guide.stage).toBe("supplies");
  });

  test("steps run in order: a step out of turn is refused", () => {
    expect(applyGuideIntent(built("hq"), afterLoot, { type: "guide_next", step: "supplies" }, now, world)).toEqual({ ok: false, reason: "not_current" });
    expect(applyGuideIntent(built("hq"), afterLoot, { type: "guide_next", step: "loot" as GuideStep }, now, world)).toEqual({ ok: false, reason: "unknown_step" });
  });

  test("supplies need the farm and the armory", () => {
    const sup: GuideState = { stage: "supplies", loot: [...ALL_LOOT] };
    expect(applyGuideIntent(built("farm"), sup, { type: "guide_next", step: "supplies" }, now, world)).toEqual({ ok: false, reason: "requirement_unmet" });
    const r = run(built("farm", "armory"), sup, [{ type: "guide_next", step: "supplies" }]);
    expect(r.guide.stage).toBe("barracks");
  });

  test("the barracks step needs the barracks, the train step needs ten infantry, the wall needs the watchtower", () => {
    const barracks: GuideState = { stage: "barracks", loot: [...ALL_LOOT] };
    expect(applyGuideIntent(fresh(), barracks, { type: "guide_next", step: "barracks" }, now, world)).toEqual({ ok: false, reason: "requirement_unmet" });
    expect(applyGuideIntent(built("barracks"), barracks, { type: "guide_next", step: "barracks" }, now, world)).toMatchObject({ ok: true });

    const train: GuideState = { stage: "train", loot: [...ALL_LOOT] };
    const nine = { ...built("barracks"), troops: { ...built().troops, infantry: GUIDE_RECRUITS - 1 } };
    expect(applyGuideIntent(nine, train, { type: "guide_next", step: "train" }, now, world)).toEqual({ ok: false, reason: "requirement_unmet" });
    const ten = { ...nine, troops: { ...nine.troops, infantry: GUIDE_RECRUITS } };
    expect(applyGuideIntent(ten, train, { type: "guide_next", step: "train" }, now, world)).toMatchObject({ ok: true });

    const wall: GuideState = { stage: "wall", loot: [...ALL_LOOT] };
    expect(applyGuideIntent(fresh(), wall, { type: "guide_next", step: "wall" }, now, world)).toEqual({ ok: false, reason: "requirement_unmet" });
    expect(applyGuideIntent(built("watchtower"), wall, { type: "guide_next", step: "wall" }, now, world)).toMatchObject({ ok: true, guide: { stage: "raid" } });
  });

  test("recruits still in training pass the train step, and stand ready when the tower does", () => {
    const onTheWay: BaseState = { ...built("barracks", "watchtower"), training: { troop: "infantry", count: GUIDE_RECRUITS, startedAt: now, endsAt: now + 60_000 } };
    const r = run(onTheWay, { stage: "train", loot: [...ALL_LOOT] }, [{ type: "guide_next", step: "train" }]);
    expect(r.guide.stage).toBe("wall");
    expect(r.base.troops.infantry).toBe(0);
    const ready = run(r.base, r.guide, [{ type: "guide_next", step: "wall" }]);
    expect(ready.guide.stage).toBe("raid");
    expect(ready.base.troops.infantry).toBe(GUIDE_RECRUITS);
    expect(ready.base.training).toBeNull();
    // Too few on the way is still too few.
    const few: BaseState = { ...onTheWay, training: { ...onTheWay.training!, count: GUIDE_RECRUITS - 1 } };
    expect(applyGuideIntent(few, { stage: "train", loot: [...ALL_LOOT] }, { type: "guide_next", step: "train" }, now, world)).toEqual({ ok: false, reason: "requirement_unmet" });
  });

  test("a step's check runs on the base at `now`: a finished build counts", () => {
    const b = { ...fresh(), queue: { building: "hq" as const, toLevel: 1, startedAt: T0, endsAt: T0 + 5_000 }, resources: { food: 0, materiel: 50, funds: 50, support: 0, water: 0, fuel: 0 } };
    expect(applyGuideIntent(b, { stage: "hq", loot: [...ALL_LOOT] }, { type: "guide_next", step: "hq" }, T0 + 1_000, world)).toEqual({ ok: false, reason: "requirement_unmet" });
    expect(applyGuideIntent(b, { stage: "hq", loot: [...ALL_LOOT] }, { type: "guide_next", step: "hq" }, T0 + 6_000, world)).toMatchObject({ ok: true });
  });
});

describe("the first raid", () => {
  test("an opening base (ten infantry, watchtower 1) wins, and the same base always gets the same battle", () => {
    const b = { ...built("watchtower"), troops: { ...built().troops, infantry: GUIDE_RECRUITS } };
    const a = guideRaid(b);
    expect(a.held).toBe(true);
    expect(a.battle.victory).toBe(false);
    expect(guideRaid(b).battle).toEqual(a.battle);
    expect(a.state.troops.infantry).toBeLessThan(GUIDE_RECRUITS);
    expect(a.state.troops.infantry + a.battle.defenderKilled.infantry).toBe(GUIDE_RECRUITS);
  });

  test("losses: the killed are gone or wounded, nothing else moves", () => {
    const b = { ...built("watchtower"), troops: { ...built().troops, infantry: GUIDE_RECRUITS } };
    const r = guideRaid(b);
    const killed = r.battle.defenderKilled.infantry;
    expect(r.state.wounded.infantry).toBe(killed - Math.floor(killed * 0.2));
    expect(r.state.resources).toEqual(b.resources);
  });

  test("a base with no troops does not hold", () => {
    const r = guideRaid(built("watchtower"));
    expect(r.held).toBe(false);
    expect(r.battle.victory).toBe(true);
  });

  test("the watchtower's defence is never below no defence and only grows with the level", () => {
    expect(watchtowerDefence({ levels: { ...fresh().levels, watchtower: 0 } })).toBe(1);
    expect(watchtowerDefence({ levels: { ...fresh().levels, watchtower: 1 } })).toBe(1);
    expect(watchtowerDefence({ levels: { ...fresh().levels, watchtower: 3 } })).toBeLessThan(1);
  });

  test("the raid pays its reward once and ends the guide, when the base holds", () => {
    const b = { ...built("watchtower"), troops: { ...built().troops, infantry: GUIDE_RECRUITS } };
    const r = applyGuideIntent(b, { stage: "raid", loot: [...ALL_LOOT] }, { type: "guide_next", step: "raid" }, now, world);
    expect(r.ok).toBe(true);
    if (!r.ok) return;
    expect(r.guide).toEqual({ stage: "done", loot: [...ALL_LOOT] });
    expect(r.raid?.held).toBe(true);
    expect(r.base.resources.food).toBe(advance(b, now, world).resources.food + (GUIDE_RAID_REWARD.resources?.food ?? 0));
    expect(applyGuideIntent(r.base, r.guide, { type: "guide_next", step: "raid" }, now, world)).toEqual({ ok: false, reason: "guide_done" });
  });

  test("a base that does not hold still pays the reward and ends the guide, with no retry", () => {
    const b = built("watchtower");
    const r = applyGuideIntent(b, { stage: "raid", loot: [...ALL_LOOT] }, { type: "guide_next", step: "raid" }, now, world);
    expect(r.ok).toBe(true);
    if (!r.ok) return;
    expect(r.guide).toEqual({ stage: "done", loot: [...ALL_LOOT] });
    expect(r.raid?.held).toBe(false);
    expect(r.base.resources.food).toBe(advance(b, now, world).resources.food + (GUIDE_RAID_REWARD.resources?.food ?? 0));
    expect(applyGuideIntent(r.base, r.guide, { type: "guide_next", step: "raid" }, now, world)).toEqual({ ok: false, reason: "guide_done" });
  });
});

describe("guide skip and finished accounts", () => {
  test("skip grants the piles not yet collected and ends the guide", () => {
    const b = fresh();
    const r = applyGuideIntent(b, { stage: "loot", loot: ["crates"] }, { type: "guide_skip" }, now, world);
    expect(r.ok).toBe(true);
    if (!r.ok) return;
    expect(r.guide).toEqual({ stage: "done", loot: [...ALL_LOOT] });
    // The crates were collected before the skip, so only the other three piles are paid here.
    expect(r.base.resources.food).toBe(GUIDE_COST.food);
    expect(r.base.resources.materiel).toBe(0);
    expect(r.base.resources.funds).toBe(GUIDE_COST.funds);
    expect(r.base.resources.water).toBe(0);
  });

  test("skip with every pile collected grants nothing more", () => {
    const all = run(fresh(), START_GUIDE, lootAll());
    const r = applyGuideIntent(all.base, all.guide, { type: "guide_skip" }, now, world);
    expect(r.ok && r.base.resources).toEqual(advance(all.base, now, world).resources);
  });

  test("skip at any step ends the guide; skip after that is refused", () => {
    const r = applyGuideIntent(fresh(), { stage: "wall", loot: [] }, { type: "guide_skip" }, now, world);
    expect(r.ok && r.guide.stage).toBe("done");
    expect(applyGuideIntent(fresh(), FINISHED_GUIDE, { type: "guide_skip" }, now, world)).toEqual({ ok: false, reason: "guide_done" });
  });

  test("a finished guide refuses loot and steps", () => {
    expect(applyGuideIntent(fresh(), FINISHED_GUIDE, { type: "guide_loot", item: "crates" }, now, world)).toEqual({ ok: false, reason: "guide_done" });
  });

  test("the stored row parses back, and corrupt rows do not", () => {
    expect(parseGuideState("supplies", ["crates", "sacks"])).toEqual({ stage: "supplies", loot: ["crates", "sacks"] });
    expect(parseGuideState("done", [])).toEqual(FINISHED_GUIDE);
    expect(parseGuideState("nope", [])).toBeNull();
    expect(parseGuideState("loot", ["trees"])).toBeNull();
    expect(parseGuideState("loot", "crates")).toBeNull();
    expect(parseGuideState("loot", ["crates", "crates"])).toEqual({ stage: "loot", loot: ["crates"] });
  });

  test("a new base starts with the guide at its first step, and the developed base is not the new base", () => {
    expect(START_GUIDE.stage).toBe("loot");
    expect(createBaseState(T0).levels.hq).toBe(1);
    expect(fresh().levels.hq).toBe(0);
  });
});

describe("the whole opening, through the real queue and training", () => {
  test("loot, six builds, ten recruits, the wall and the first raid: the guide ends with the base held", () => {
    let b = fresh();
    let g: GuideState = START_GUIDE;
    let t = T0;
    const step = (intent: GuideIntent) => {
      const r = applyGuideIntent(b, g, intent, t, world);
      if (!r.ok) throw new Error(`refused ${intent.type}: ${r.reason}`);
      b = r.base;
      g = r.guide;
      return r;
    };
    const build = (id: BuildingId) => {
      const r = startUpgrade(b, id, t, NO_WORLD);
      if (!r.ok) throw new Error(`build ${id} refused: ${r.reason}`);
      b = r.state;
      t = b.queue!.endsAt;
      b = advance(b, t, NO_WORLD);
    };
    for (const item of GUIDE_LOOT_IDS) step({ type: "guide_loot", item });
    expect(g.stage).toBe("hq");
    build("hq");
    step({ type: "guide_next", step: "hq" });
    build("farm");
    build("armory");
    step({ type: "guide_next", step: "supplies" });
    build("barracks");
    step({ type: "guide_next", step: "barracks" });
    const tr = startTraining(b, "infantry", GUIDE_RECRUITS, t, NO_WORLD);
    expect(tr.ok).toBe(true);
    if (!tr.ok) return;
    b = tr.state;
    t = b.training!.endsAt;
    b = advance(b, t, NO_WORLD);
    expect(b.troops.infantry).toBe(GUIDE_RECRUITS);
    step({ type: "guide_next", step: "train" });
    build("watchtower");
    step({ type: "guide_next", step: "wall" });
    const raid = step({ type: "guide_next", step: "raid" });
    expect(raid.raid?.held).toBe(true);
    expect(g.stage).toBe("done");
  });
});
