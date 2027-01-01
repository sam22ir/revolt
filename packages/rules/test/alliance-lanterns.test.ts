import { expect, test } from "vitest";
import {
  addSparks, ALLIANCE_LEVELS, allianceLessonLevel, allianceLevelFor, alliancePerks, allianceTerritoryOf, buildNeeds, buyFromShop, checkShop, donationSparks, donate, DONATION_SPARKS_PER_DAY,
  FIRST_LESSON_BONUS, GIVE_POINTS, givePoints, createBaseState, isBaseState, LANTERN_IDS, LANTERN_KIND, lanternCap, lanternRaidOn, lanternWinsNeeded, lessonBlock, lessonTop, mapResources,
  memberCap, missionDay, missionDayStart, nearLantern, NO_WORLD, raiseBuild, rallyCap, RALLY_MAX_PARTICIPANTS, SHOP, SHOP_OFFER_IDS, siteNeeds, sparksForDonation, sparksOn, startBuild, strikeLantern,
  type AllianceBuildings, type AllianceBuildSite, type BaseState,
} from "../src/index.ts";

const HOUR = 3_600_000;
const T0 = Date.UTC(2026, 5, 1, 12);
const post = (n: number, x: number, y: number, level = 1): AllianceBuildSite => ({ building: LANTERN_IDS[n - 1]!, x, y, level, donated: mapResources(() => 0), workers: 20, startedAt: 0, completedAt: 1 });
const town = (over: Partial<AllianceBuildings> = {}): AllianceBuildings => ({ hq: { x: 50, y: 50 }, donationPoints: 3000, builds: [], ...over });
const place = (s: AllianceBuildings, x: number, y: number) => startBuild(s, { actor: "leader", era: "liberation", building: LANTERN_KIND, x, y, now: T0 });

test("lantern posts carry the ground along, take no building slot, and stop at the alliance's limit", () => {
  const first = place(town(), 56, 50);
  expect(first).toMatchObject({ ok: true, site: { building: "lantern_1", level: 0 } });
  const lit = town({ builds: [post(1, 56, 50)] });
  expect(allianceTerritoryOf(lit).tiles.has("60,50")).toBe(true);
  expect(allianceTerritoryOf(town()).tiles.has("60,50")).toBe(false);
  expect(place(lit, 61, 50), "the next stands at the edge of the first's light").toMatchObject({ ok: true, site: { building: "lantern_2" } });
  expect(place(lit, 66, 50)).toEqual({ ok: false, reason: "not_connected" });
  expect(place(lit, 58, 52), "not on top of each other").toEqual({ ok: false, reason: "tile_taken" });
  const full = town({ builds: [post(1, 56, 50), post(2, 61, 50), post(3, 66, 50)] });
  expect(place(full, 71, 50), "three at level 3").toEqual({ ok: false, reason: "lanterns_full" });
  expect(place({ ...full, lessons: { far_lights: 500 } }, 71, 50).ok, "the lesson allows one more").toBe(true);
  expect(startBuild(full, { actor: "leader", era: "liberation", building: "academy", x: 46, y: 50, now: T0 }).ok, "posts take no slot").toBe(true);
  expect(startBuild(town(), { actor: "leader", era: "liberation", building: "lantern_4", x: 56, y: 50, now: T0 })).toEqual({ ok: false, reason: "unknown_building" });
  expect(place(town({ builds: [post(2, 61, 50)] }), 44, 50), "a freed number is used again").toMatchObject({ site: { building: "lantern_1" } });
});

test("a chain cut in the middle goes out behind the cut; a higher post reaches further", () => {
  const chain = [post(1, 56, 50), post(2, 61, 50), post(3, 66, 50)];
  expect(allianceTerritoryOf(town({ builds: chain })).inactive).toEqual([]);
  const cut = allianceTerritoryOf(town({ builds: [chain[0]!, { ...chain[1]!, level: 0, completedAt: null }, chain[2]!] }));
  expect(cut.inactive).toEqual([{ building: "lantern_3" }]);
  expect(allianceTerritoryOf(town({ builds: [post(1, 56, 50, 3)] })).tiles.has("62,50")).toBe(true);
  const top = raiseBuild(town({ donationPoints: 1e6, builds: [post(1, 56, 50, 3)] }), { actor: "leader", building: "lantern_1", now: T0 });
  expect(top, "three levels and no more").toEqual({ ok: false, reason: "top_level" });
});

test("ten levels: each asks more and never gives less", () => {
  expect(ALLIANCE_LEVELS).toHaveLength(10);
  for (const [i, row] of ALLIANCE_LEVELS.entries()) {
    const before = ALLIANCE_LEVELS[i - 1];
    if (before === undefined) continue;
    expect(row.donationPoints).toBeGreaterThan(before.donationPoints);
    for (const k of ["slots", "hqRadius", "lanterns", "members"] as const) expect(row[k], `${k} at ${i + 1}`).toBeGreaterThanOrEqual(before[k]);
  }
  expect([memberCap(1, {}), memberCap(10, { open_tents: 18000 }), memberCap(99, {})]).toEqual([30, 60, 35]);
  expect([lanternCap(1, {}), lanternCap(10, { far_lights: 18000 })]).toEqual([1, LANTERN_IDS.length]);
  expect([rallyCap({}), rallyCap({ great_columns: 1500 })]).toEqual([RALLY_MAX_PARTICIPANTS, RALLY_MAX_PARTICIPANTS + 4]);
});

test("the academy opens a lesson's higher levels; what the alliance itself gains is no member's perk", () => {
  expect([lessonTop(0), lessonTop(2), lessonTop(5)]).toEqual([1, 3, 5]);
  expect(lessonBlock(0, 0)).toBeNull();
  expect(lessonBlock(500, 0), "learned stays, more waits for the academy").toBe("alliance_academy");
  expect(lessonBlock(500, 1)).toBeNull();
  expect(lessonBlock(18000, 5)).toBe("lesson_done");
  expect(allianceLessonLevel(500)).toBe(1);
  expect(alliancePerks([post(1, 0, 0)], { open_tents: 500, far_lights: 500, great_columns: 500, sure_masons: 500, swift_paths: 500 })).toEqual({ march_speed: 0.03 });
  expect([givePoints(false), givePoints(true)]).toEqual([GIVE_POINTS, GIVE_POINTS * (1 + FIRST_LESSON_BONUS)]);
  const site = { ...post(1, 0, 0), level: 0, completedAt: null };
  expect(siteNeeds(site, { sure_masons: 500 }).ms).toBe(Math.round(buildNeeds("lantern_1", 1).ms * 0.92));
});

const raidDays = (s: AllianceBuildings) => Array.from({ length: 40 }, (_, i) => lanternRaidOn("ally", s, missionDay(T0, "algeria") + i, "algeria"));

test("the army comes for the last light, in the evening, every other day, and never for a small alliance", () => {
  const s = town({ builds: [post(1, 56, 50), post(2, 61, 50), post(3, 44, 50)] });
  const raids = raidDays(s).filter((r) => r !== null);
  expect(raids).toHaveLength(20);
  for (const r of raids) {
    expect(r.post).toBe("lantern_2");
    const hour = (r.at - missionDayStart(r.day, "algeria")) / HOUR;
    expect(hour).toBeGreaterThanOrEqual(19);
    expect(hour).toBeLessThan(22);
    expect(r.at - r.seenAt).toBe(7 * HOUR);
  }
  expect(raidDays(s), "everyone works out the same").toEqual(raidDays(s));
  expect(raidDays(town({ builds: [post(1, 56, 50)] })).every((r) => r === null)).toBe(true);
  const fresh = raids[0]!;
  const late = town({ builds: [post(1, 56, 50), post(3, 44, 50), { ...post(2, 61, 50), completedAt: fresh.seenAt + 1 }] });
  expect(lanternRaidOn("ally", late, fresh.day, "algeria")?.post, "one lit after it set out is not its aim").not.toBe("lantern_2");
  expect([lanternWinsNeeded(1), lanternWinsNeeded(3), lanternWinsNeeded(10)]).toEqual([2, 3, 5]);
  expect([nearLantern({ x: 0, y: 0 }, { x: 12, y: 3 }), nearLantern({ x: 0, y: 0 }, { x: 13, y: 0 })]).toEqual([true, false]);
});

test("a struck post loses a level, and the lowest goes dark until it is lit again", () => {
  const s = town({ builds: [post(1, 56, 50), post(2, 61, 50, 2)] });
  const raid = lanternRaidOn("ally", s, raidDays(s).find((r) => r !== null)!.day, "algeria")!;
  const once = strikeLantern(s, raid);
  expect(once.builds[1]).toMatchObject({ level: 1, completedAt: 1 });
  const dark = strikeLantern(once, raid);
  expect(dark.builds[1]).toMatchObject({ level: 0, completedAt: null, workers: 0, startedAt: raid.at });
  expect(strikeLantern(dark, raid)).toEqual(dark);
  expect(donate(dark, "lantern_2", { food: 50 }, mapResources(() => 100)).ok, "members light it again").toBe(true);
});

test("sparks: earned by giving, limited by the day, spent in the shop, kept in the saved camp", () => {
  const base = (): BaseState => createBaseState(T0);
  const day = missionDay(T0, "algeria");
  expect(donationSparks(base(), 400, day)).toBe(10);
  const much = sparksForDonation(base(), 1e6, day);
  expect(sparksOn(much, day)).toMatchObject({ have: DONATION_SPARKS_PER_DAY, donated: DONATION_SPARKS_PER_DAY });
  expect(sparksForDonation(much, 1e6, day), "no more today").toEqual(much);
  expect(donationSparks(much, 1e6, day + 1), "a new day").toBe(DONATION_SPARKS_PER_DAY);
  expect(donationSparks(much, 1e6, day - 1), "a clock that goes back earns nothing").toBe(0);
  const p = { allianceLevel: 1, day, now: T0, world: NO_WORLD, background: "algeria" as const };
  expect(buyFromShop(base(), "quick_quarter", p)).toEqual({ ok: false, reason: "too_few_sparks" });
  let s = addSparks(base(), 500, day);
  expect(checkShop(s, "quick_hour", 1, day)).toBe("shop_level");
  for (let i = 0; i < SHOP.quick_quarter.perDay; i++) {
    const r = buyFromShop(s, "quick_quarter", p);
    if (!r.ok) throw new Error(r.reason);
    s = r.state;
  }
  expect([s.items?.any_15, s.sparks?.have, isBaseState(s)]).toEqual([3, 440, true]);
  expect(buyFromShop(s, "quick_quarter", p)).toEqual({ ok: false, reason: "sold_out" });
  expect(checkShop(s, "quick_quarter", 1, day + 1)).toBeNull();
  for (const id of SHOP_OFFER_IDS) expect(SHOP[id].level, id).toBeLessThanOrEqual(allianceLevelFor(1e9));
  expect(isBaseState({ ...s, sparks: { have: -1, day, donated: 0, bought: {} } })).toBe(false);
});
