import { expect, test } from "vitest";
import {
  advance,
  alliancePerks,
  ALLIANCE_BUILDING_MAX_LEVEL,
  ALLIANCE_BUILDINGS,
  ALLIANCE_CREW_MAX,
  marchesOut,
  allianceLessonLeft,
  allianceLessonLevel,
  allianceTerritoryOf,
  buildNeeds,
  checkMarch,
  chestFor,
  companionCount,
  deliverWorkers,
  finishBuild,
  walkHome,
  donate,
  giftsOf,
  giveCost,
  GUARD_STAY_MS,
  GUARDS_PER_CAMP,
  guardTroops,
  helpMs,
  HELP_REDUCTION_MS,
  healingLessons,
  isBaseState,
  lessonBonus,
  mapResources,
  MAX_PARCELS,
  NO_WORLD,
  openGift,
  orderSweep,
  raiseBuild,
  samePerks,
  sendGuard,
  sendLimit,
  sendResources,
  settleSweeps,
  siteLevel,
  storageCapFor,
  sweepPlanFor,
  SWEEP_WINDOW_MS,
  takeLimit,
  trainingLessons,
  workersWanted,
  ZERO_TROOPS,
  type AllianceBuildings,
  type AllianceBuildSite,
  type BaseState,
} from "../src/index.ts";
import { stringSeed } from "../src/tactics.ts";
import { base, HOUR, rich, T0 } from "./helpers.ts";

const men = (infantry: number) => ({ ...ZERO_TROOPS, infantry });
const old: AllianceBuildSite = { building: "field_hospital", x: 53, y: 50, donated: { ...ALLIANCE_BUILDINGS.field_hospital.donation }, workers: 40, startedAt: T0, completedAt: T0 };
const village = (points: number, site: AllianceBuildSite = old): AllianceBuildings => ({ hq: { x: 50, y: 50 }, donationPoints: points, builds: [site] });

test("a building raised: asks more, keeps working and holding ground meanwhile, and gives more once done", () => {
  expect(siteLevel(old), "one from before levels stands at 1").toBe(1);
  expect(raiseBuild(village(999), { actor: "leader", building: "field_hospital", now: T0 })).toEqual({ ok: false, reason: "alliance_level" });
  expect(raiseBuild(village(1000), { actor: "officer", building: "field_hospital", now: T0 })).toEqual({ ok: false, reason: "no_permission" });
  expect(raiseBuild(village(1000), { actor: "leader", building: "training_camp", now: T0 })).toEqual({ ok: false, reason: "no_build" });
  const r = raiseBuild(village(1000), { actor: "leader", building: "field_hospital", now: T0 + 5 });
  if (!r.ok) throw new Error(r.reason);
  expect(r.site).toMatchObject({ level: 1, workers: 0, completedAt: null });
  expect(raiseBuild(r.state, { actor: "leader", building: "field_hospital", now: T0 }), "one level at a time").toEqual({ ok: false, reason: "already_built" });
  expect(allianceTerritoryOf(r.state).active, "still holds its ground").toEqual([{ building: "field_hospital" }]);
  expect(alliancePerks(r.state.builds, {}), "still works").toEqual({ heal_time: 0.2 });
  const need = buildNeeds("field_hospital", 2);
  expect(need.donation.food).toBe(600);
  expect(workersWanted(r.site, 0), "room for more than it asks").toBe(need.workers * ALLIANCE_CREW_MAX);
  const d = donate(r.state, "field_hospital", need.donation, mapResources(() => 1e6));
  if (!d.ok) throw new Error(d.reason);
  const w = deliverWorkers(d.state, "field_hospital", need.workers, T0 + 9);
  if (!w.ok) throw new Error(w.reason);
  expect(alliancePerks(w.state.builds, {}), "the workers are at it").toEqual({ heal_time: 0.2 });
  const up = finishBuild(w.state, "field_hospital", T0 + 9 + need.ms);
  expect(siteLevel(up.builds[0]!)).toBe(2);
  expect(alliancePerks(up.builds, {})).toEqual({ heal_time: 0.25 });
  expect(raiseBuild(village(1e9, { ...old, level: ALLIANCE_BUILDING_MAX_LEVEL }), { actor: "leader", building: "field_hospital", now: T0 })).toEqual({ ok: false, reason: "top_level" });
});

test("lessons: levels from points, the end, and what they add to the buildings", () => {
  expect([0, 499, 500, 1500, 17999, 18000, 1e9].map(allianceLessonLevel)).toEqual([0, 0, 1, 2, 4, 5, 5]);
  expect([allianceLessonLeft(0), allianceLessonLeft(450), allianceLessonLeft(18000)]).toEqual([500, 50, null]);
  expect(giveCost(3)).toMatchObject({ food: 180, materiel: 180, funds: 0 });
  expect(giveCost(0), "a camp without a command post pays like the first level").toEqual(giveCost(1));
  expect(alliancePerks([], { swift_paths: 1500, herb_gardens: 499 })).toEqual({ march_speed: 0.06 });
  expect(alliancePerks([{ ...old, level: 0, completedAt: null }], {}), "not built yet: nothing").toEqual({});
  expect([samePerks(undefined, {}), samePerks({ carry: 0.1 }, { carry: 0.1 }), samePerks({ carry: 0.1 }, {})]).toEqual([true, true, false]);
});

test("what the alliance gives is read by the same rules as a village's lesson", () => {
  const s: BaseState = { ...rich(), perks: { heal_time: 0.2, train_time: 0.1, storage: 0.1 } };
  expect(isBaseState(s)).toBe(true);
  expect(isBaseState({ ...s, perks: { gold: 1 } })).toBe(false);
  expect(healingLessons(s).time).toBe(0.2);
  expect(trainingLessons(s).time).toBe(0.1);
  expect(storageCapFor(s).food).toBe(Math.floor(storageCapFor(rich()).food * 1.1));
  expect(lessonBonus({ ...s, lessons: ["convalescence"] }, "heal_time")).toBeCloseTo(0.4);
});

test("help takes a share of a long job and never less than a minute", () => {
  expect(helpMs({ startedAt: T0, endsAt: T0 + HOUR / 2 })).toBe(HELP_REDUCTION_MS);
  expect(helpMs({ startedAt: T0, endsAt: T0 + 10 * HOUR })).toBe(10 * 60_000);
  expect(helpMs({ startedAt: T0, endsAt: T0 + 10 * HOUR }, 0.5)).toBe(15 * 60_000);
});

test("a parcel of resources: paid by one, waiting for the other, within both their days", () => {
  const p = { id: "p1", handle: "AMINA", now: T0, sentToday: 0, takenToday: 0 };
  const a = rich();
  const b = base();
  const r = sendResources(a, b, { food: 100.9, materiel: 50, support: 40 }, p);
  if (!r.ok) throw new Error(r.reason);
  expect(r.total).toBe(150);
  expect(a.resources.food - r.sender.resources.food).toBe(100);
  expect(r.sender.resources.support, "support is not sent").toBe(a.resources.support);
  expect(giftsOf(r.receiver).parcels.at(-1)).toMatchObject({ from: "member", who: "AMINA", reward: { resources: { food: 100, materiel: 50 } } });
  expect(isBaseState(r.receiver)).toBe(true);
  const opened = openGift(r.receiver, { gift: "parcel", id: "p1" }, { day: 1, now: T0, world: NO_WORLD, background: "algeria" });
  expect(opened.ok && opened.state.resources.food).toBe(Math.min(storageCapFor(b).food, b.resources.food + 100));
  expect(sendResources(a, b, { food: -4 }, p)).toEqual({ ok: false, reason: "nothing_offered" });
  expect(sendResources(a, b, { food: 1e9 }, p)).toEqual({ ok: false, reason: "insufficient" });
  expect(sendResources(a, b, { food: 100 }, { ...p, sentToday: sendLimit(a.levels.hq) - 99 })).toEqual({ ok: false, reason: "send_limit" });
  expect(sendResources(a, b, { food: 100 }, { ...p, takenToday: takeLimit(b.levels.hq) - 99 })).toEqual({ ok: false, reason: "take_limit" });
  const full = { ...b, gifts: { ...giftsOf(b), parcels: Array.from({ length: MAX_PARCELS }, (_, i) => ({ id: `x${i}`, from: "neighbour" as const, at: T0, reward: {} })) } };
  expect(sendResources(a, full, { food: 100 }, p), "an unopened parcel is never pushed out").toEqual({ ok: false, reason: "gifts_full" });
});

test("fighters lent: they walk there, stand guard, and come home whole", () => {
  const a: BaseState = { ...rich(), troops: men(80) };
  const who = { id: "g1", from: { x: 10, y: 10 }, to: { x: 16, y: 10 }, fromHandle: "AMINA", toHandle: "OMAR", now: T0 };
  const r = sendGuard(a, base(), men(50), who);
  if (!r.ok) throw new Error(String(r.reason));
  expect(isBaseState(r.sender) && isBaseState(r.receiver)).toBe(true);
  expect(r.sender.troops.infantry).toBe(30);
  const { arriveAt, returnAt } = r.march;
  expect(returnAt).toBe(arriveAt + GUARD_STAY_MS + (arriveAt - T0));
  expect([T0, arriveAt, arriveAt + GUARD_STAY_MS - 1, arriveAt + GUARD_STAY_MS].map((t) => guardTroops(r.receiver, t).infantry)).toEqual([0, 50, 50, 0]);
  expect(advance(r.sender, returnAt - 1, NO_WORLD).troops.infantry).toBe(30);
  const home = advance(r.sender, returnAt, NO_WORLD);
  expect([home.troops.infantry, home.marches.length, home.story.victories]).toEqual([80, 0, a.story.victories]);
  expect(checkMarch({ ...r.sender, marches: [r.march, { ...r.march, id: "g2" }] }, men(5)), "a guard takes no march's place").toBeNull();
  expect(sendGuard(a, base(), men(500), who)).toEqual({ ok: false, reason: "not_enough_troops" });
  const crowd = { ...base(), guards: Array.from({ length: GUARDS_PER_CAMP }, (_, i) => ({ id: `${i}`, handle: "X", troops: men(1), from: T0, until: T0 + HOUR })) };
  expect(sendGuard(a, crowd, men(5), who)).toEqual({ ok: false, reason: "guards_full" });
  expect(sendGuard(a, crowd, men(5), { ...who, now: T0 + HOUR }).ok, "those who left make room").toBe(true);
});

test("the army meets the guards too, and the camp loses only its own", () => {
  const seed = stringSeed("acc");
  let w = Math.floor(T0 / SWEEP_WINDOW_MS) + 3;
  const levels = { ...rich().levels, hq: 6 };
  while (sweepPlanFor(seed, w, levels) === null) w++;
  const plan = sweepPlanFor(seed, w, levels)!;
  const start: BaseState = { ...rich(), levels, troops: men(20), marches: [], lastUpdated: plan.warnAt, sweep: { settledWindow: w - 1, calmUntil: 0, order: null, survived: 0, beaten: 0 } };
  const ctx = { now: plan.arriveAt - 1, world: NO_WORLD, accountId: "acc" };
  const run = (s: BaseState) => {
    const o = orderSweep(s, "defend", ctx);
    if (!o.ok) throw new Error(o.reason);
    return settleSweeps(o.state, { ...ctx, now: plan.arriveAt + 1 });
  };
  const alone = run(start);
  const friends = run({ ...start, guards: [{ id: "g", handle: "AMINA", troops: men(4000), from: plan.warnAt - HOUR, until: plan.arriveAt + HOUR }] });
  expect(alone.reports[0]?.result).toBe("defeat");
  expect(friends.reports[0]?.result).toBe("victory");
  const r = friends.reports[0]!;
  expect(r.survivors.infantry + r.wounded.infantry + r.lost.infantry, "the report counts the camp's own").toBe(20);
  expect(friends.state.troops.infantry).toBeGreaterThan(alone.state.troops.infantry);
  const noneHome = run({ ...start, troops: men(0), guards: [{ id: "g", handle: "AMINA", troops: men(4000), from: plan.warnAt - HOUR, until: plan.arriveAt + HOUR }] });
  expect(noneHome.reports[0]?.result, "guards hold an empty camp").toBe("victory");
  expect(noneHome.state.troops.infantry).toBe(0);
});

test("companions keep a small alliance company, and chests grow with the win", () => {
  expect([0, 1, 2, 3, 4, 5, 30].map(companionCount)).toEqual([0, 4, 3, 2, 1, 0, 0]);
  expect(chestFor("post", 5).resources?.food).toBe(200);
  expect(chestFor("fortress", 1).items).toEqual({ any_60: 1, any_15: 2 });
});

test("workers walk home from the building when it is done", () => {
  const p = { id: "w", building: "field_hospital", site: { x: 9, y: 9 }, from: { x: 1, y: 1 }, troops: men(40), departAt: T0, arriveAt: T0 + 1000, finishedAt: T0 + 5000, now: T0 + 5000 };
  const out: BaseState = { ...rich(), troops: men(10) };
  const s = walkHome(out, p);
  expect(isBaseState(s)).toBe(true);
  expect([s.troops.infantry, s.marches[0]?.returnAt]).toEqual([10, T0 + 6000]);
  expect(marchesOut(s), "a march like any other until they are home").toBe(1);
  const home = advance(s, T0 + 6000, NO_WORLD);
  expect([home.troops.infantry, home.marches.length]).toEqual([50, 0]);
  expect(walkHome(out, { ...p, now: T0 + 6000 }), "read later: home already").toMatchObject({ troops: men(50), marches: [] });
});
