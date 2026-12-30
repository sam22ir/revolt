import { test } from "vitest";
import {
  ALLIANCE_BUILDING_IDS,
  ALLIANCE_BUILDING_MAX_LEVEL,
  ALLIANCE_BUILDINGS,
  ALLIANCE_LEVELS,
  ALLIANCE_MAX_LEVEL,
  ALLIANCE_WORKER_TROOP,
  allianceLevelFor,
  allianceTerritoryOf,
  claimedTiles,
  deliverWorkers,
  finishBuild,
  siteNeeds,
  donate,
  donationLeft,
  donationMet,
  ERA_IDS,
  isAllianceBuildingId,
  LANTERN_IDS,
  mapResources,
  RESOURCE_IDS,
  slotsFor,
  startBuild,
  workersWanted,
  TROOP_IDS,
  tileKey,
  type AllianceBuildings,
  type Resources,
} from "../src/index.ts";
import { ex } from "./helpers.ts";

const NOW = Date.UTC(2026, 0, 1);
const rich: Resources = mapResources(() => 1_000_000);
const fresh = (over: Partial<AllianceBuildings> = {}): AllianceBuildings => ({ hq: { x: 50, y: 50 }, donationPoints: 0, builds: [], ...over });

/** Donate the whole requirement and deliver all the workers, so the build is finished. */
const finish = (s: AllianceBuildings, building: string, now = NOW): AllianceBuildings => {
  const d = donate(s, building, ALLIANCE_BUILDINGS[building as keyof typeof ALLIANCE_BUILDINGS].donation, rich);
  if (!d.ok) throw new Error(`donate failed: ${d.reason}`);
  const w = deliverWorkers(d.state, building, ALLIANCE_BUILDINGS[building as keyof typeof ALLIANCE_BUILDINGS].workers, now);
  if (!w.ok) throw new Error(`workers failed: ${w.reason}`);
  return finishBuild(w.state, building, Infinity);
};

test("data: ids, eras, effects and worker troops are consistent", () => {
  {
    const e = ex("the building ids, era 1 first");
    e([...ALLIANCE_BUILDING_IDS], "ids").toEqual(["field_hospital", "command_post", "training_camp", "shared_store", "lookout_tower", "academy", "radio_tower", "supply_depot", ...LANTERN_IDS]);
    e(ALLIANCE_BUILDING_IDS.filter((id) => ALLIANCE_BUILDINGS[id].era === "modern"), "eras").toEqual(["radio_tower", "supply_depot"]);
    e(isAllianceBuildingId("field_hospital"), "known").toBe(true);
    e(isAllianceBuildingId("farm"), "not an alliance building").toBe(false);
  }
  {
    const e = ex("every number is a finite, non-negative value");
    for (const id of ALLIANCE_BUILDING_IDS) {
      const def = ALLIANCE_BUILDINGS[id];
      e(RESOURCE_IDS.every((r) => Number.isFinite(def.donation[r]) && def.donation[r] >= 0), `${id} donation`).toBe(true);
      e(Number.isInteger(def.workers) && def.workers > 0, `${id} workers`).toBe(true);
      e(Number.isInteger(def.radius) && def.radius > 0, `${id} radius`).toBe(true);
      const values = def.perk?.values ?? null;
      if (values === null) continue;
      e(values.length, `${id} a value per level`).toBe(ALLIANCE_BUILDING_MAX_LEVEL);
      e(values.every((v, i) => v > 0 && v >= (values[i - 1] ?? 0)), `${id} never gives less`).toBe(true);
    }
  }
  {
    const e = ex("workers come from the era's worker troop, which is in TROOP_IDS");
    e(ALLIANCE_WORKER_TROOP.liberation, "colonial").toBe("infantry");
    e(ALLIANCE_WORKER_TROOP.modern, "modern").toBe("truck");
    e(ERA_IDS.every((era) => (TROOP_IDS as readonly string[]).includes(ALLIANCE_WORKER_TROOP[era])), "known troops").toBe(true);
  }
  {
    const e = ex("level table: rising points and slots, level 1 is free");
    e(ALLIANCE_LEVELS[0]?.donationPoints, "level 1 points").toBe(0);
    e(ALLIANCE_LEVELS.map((l) => l.slots), "slots").toEqual([2, 3, 4, 5, 6, 6, 6, 6, 6, 6]);
    e(ALLIANCE_LEVELS.every((l, i) => i === 0 || l.donationPoints > (ALLIANCE_LEVELS[i - 1]?.donationPoints ?? Infinity)), "points rise").toBe(true);
    e(ALLIANCE_MAX_LEVEL, "max").toBe(10);
  }
});

test("allianceLevelFor and slotsFor: thresholds, bad input clamps", () => {
  {
    const e = ex("level from donation points");
    e(allianceLevelFor(0), "zero").toBe(1);
    e(allianceLevelFor(999), "just below").toBe(1);
    e(allianceLevelFor(1000), "exact").toBe(2);
    e(allianceLevelFor(1e9), "huge").toBe(ALLIANCE_MAX_LEVEL);
    e(allianceLevelFor(-50), "negative").toBe(1);
    e(allianceLevelFor(Number.NaN), "NaN").toBe(1);
  }
  {
    const e = ex("slots clamp to the level table");
    e(slotsFor(1), "level 1").toBe(2);
    e(slotsFor(5), "level 5").toBe(6);
    e(slotsFor(99), "too high").toBe(6);
    e(slotsFor(0), "too low").toBe(2);
  }
});

test("startBuild: leaders only, era, unknown and duplicate kinds, slot cap", () => {
  const spot = { x: 53, y: 50, now: NOW };
  {
    const e = ex("only the leader starts a build");
    e(startBuild(fresh(), { actor: "officer", era: "liberation", building: "field_hospital", ...spot }).ok, "officer").toBe(false);
    e(startBuild(fresh(), { actor: "member", era: "liberation", building: "field_hospital", ...spot }), "member").toEqual({ ok: false, reason: "no_permission" });
  }
  {
    const e = ex("unknown kinds and kinds from another era are refused");
    e(startBuild(fresh(), { actor: "leader", era: "liberation", building: "farm", ...spot }), "unknown").toEqual({ ok: false, reason: "unknown_building" });
    e(startBuild(fresh(), { actor: "leader", era: "liberation", building: "radio_tower", ...spot }), "modern in colonial era").toEqual({ ok: false, reason: "wrong_era" });
  }
  {
    const e = ex("a valid leader build is recorded in progress");
    const r = startBuild(fresh(), { actor: "leader", era: "liberation", building: "field_hospital", ...spot });
    e(r.ok && r.state.builds.length, "one build").toBe(1);
    e(r.ok && r.site.completedAt, "in progress").toBeNull();
    e(r.ok && r.site.startedAt, "started at now").toBe(NOW);
  }
  {
    const e = ex("each kind is built once");
    const built = fresh({ builds: [{ building: "field_hospital", x: 53, y: 50, donated: { ...rich, food: 0, materiel: 0, funds: 0, support: 0, water: 0, fuel: 0 }, workers: 0, startedAt: NOW, completedAt: NOW }] });
    e(startBuild(built, { actor: "leader", era: "liberation", building: "field_hospital", x: 56, y: 50, now: NOW }), "again").toEqual({ ok: false, reason: "already_built" });
  }
  {
    const e = ex("slot cap: level 1 allows two buildings");
    const one = fresh({ builds: [{ building: "field_hospital", x: 53, y: 50, donated: mapResources(() => 0), workers: 0, startedAt: NOW, completedAt: null }, { building: "shared_store", x: 47, y: 50, donated: mapResources(() => 0), workers: 0, startedAt: NOW, completedAt: null }] });
    e(startBuild(one, { actor: "leader", era: "liberation", building: "training_camp", x: 53, y: 52, now: NOW }), "slots full").toEqual({ ok: false, reason: "slots_full" });
    const levelTwo = { ...one, donationPoints: 1000 };
    e(startBuild(levelTwo, { actor: "leader", era: "liberation", building: "training_camp", x: 53, y: 52, now: NOW }).ok, "level 2 allows three").toBe(true);
  }
});

test("startBuild: placement must be connected, not on another alliance's tiles, not on another build", () => {
  const leader = { actor: "leader" as const, era: "liberation" as const, building: "field_hospital", now: NOW };
  {
    const e = ex("disconnected spots are refused");
    e(startBuild(fresh(), { ...leader, x: 60, y: 50 }), "far").toEqual({ ok: false, reason: "not_connected" });
    e(startBuild(fresh(), { ...leader, x: -1, y: 50 }), "off map").toEqual({ ok: false, reason: "off_map" });
  }
  {
    const e = ex("a spot on another alliance's tile is refused");
    e(startBuild(fresh(), { ...leader, x: 52, y: 50 }, new Set([tileKey(52, 50)])), "claimed").toEqual({ ok: false, reason: "tile_taken" });
  }
  {
    const e = ex("unfinished builds do not extend territory");
    const started = startBuild(fresh(), { ...leader, x: 53, y: 50 });
    e(started.ok, "first build").toBe(true);
    if (started.ok) {
      const next = startBuild({ ...started.state, donationPoints: 1000 }, { actor: "leader", era: "liberation", building: "training_camp", x: 58, y: 50, now: NOW });
      e(next, "touching only an unfinished build").toEqual({ ok: false, reason: "not_connected" });
    }
  }
});

test("finished buildings extend territory, so the next build can sit beyond them", () => {
  const placed = startBuild(fresh({ donationPoints: 1000 }), { actor: "leader", era: "liberation", building: "field_hospital", x: 53, y: 50, now: NOW });
  if (!placed.ok) throw new Error("setup");
  const done = finish(placed.state, "field_hospital");
  {
    const e = ex("a finished building's disc is part of the territory");
    e(allianceTerritoryOf(done).tiles.has(tileKey(56, 50)), "hospital disc reaches x 56").toBe(true);
  }
  {
    const e = ex("the next build can sit touching the finished building");
    e(startBuild(done, { actor: "leader", era: "liberation", building: "training_camp", x: 57, y: 50, now: NOW }).ok, "connected through the hospital").toBe(true);
  }
});

test("donate: clamped per resource to the need and the donor's stock; points follow", () => {
  const s = startBuild(fresh(), { actor: "leader", era: "liberation", building: "field_hospital", x: 53, y: 50, now: NOW });
  if (!s.ok) throw new Error("setup");
  const need = ALLIANCE_BUILDINGS.field_hospital.donation;
  {
    const e = ex("an over-donation is clamped to what is still needed");
    const d = donate(s.state, "field_hospital", { food: 1e12 }, rich);
    e(d.ok && d.accepted.food, "food clamped").toBe(need.food);
    e(d.ok && d.state.donationPoints, "points = accepted").toBe(need.food);
    e(d.ok && d.donor.food, "donor pays only what was accepted").toBe(rich.food - need.food);
  }
  {
    const e = ex("the donor's stock caps the gift");
    const d = donate(s.state, "field_hospital", { food: 500 }, { ...rich, food: 120 });
    e(d.ok && d.accepted.food, "limited by stock").toBe(120);
    e(d.ok && d.donor.food, "stock empty").toBe(0);
  }
  {
    const e = ex("zero, negative, NaN and fractional offers");
    e(donate(s.state, "field_hospital", { food: 0 }, rich), "zero").toEqual({ ok: false, reason: "nothing_offered" });
    e(donate(s.state, "field_hospital", { food: -40 }, rich), "negative").toEqual({ ok: false, reason: "nothing_offered" });
    e(donate(s.state, "field_hospital", { food: Number.NaN }, rich), "NaN").toEqual({ ok: false, reason: "nothing_offered" });
    const frac = donate(s.state, "field_hospital", { food: 10.9 }, rich);
    e(frac.ok && frac.accepted.food, "fraction rounds down").toBe(10);
  }
  {
    const e = ex("partial gifts add up to the requirement, then the build is donated");
    const half = donate(s.state, "field_hospital", mapResources((id) => Math.floor(need[id] / 2)), rich);
    if (!half.ok) throw new Error(half.reason);
    const rest = donate(half.state, "field_hospital", need, rich);
    if (!rest.ok) throw new Error(rest.reason);
    const cur = rest.state;
    const site = cur.builds[0];
    e(site !== undefined && donationMet(site), "met").toBe(true);
    e(site !== undefined ? donationLeft(site).food : -1, "left").toBe(0);
    e(donate(cur, "field_hospital", { food: 1 }, rich), "nothing more").toEqual({ ok: false, reason: "nothing_offered" });
  }
  {
    const e = ex("donations to missing or finished builds are refused");
    e(donate(fresh(), "field_hospital", { food: 1 }, rich), "no build").toEqual({ ok: false, reason: "no_build" });
    const done = finish(s.state, "field_hospital");
    e(donate(done, "field_hospital", { food: 1 }, rich), "done").toEqual({ ok: false, reason: "build_done" });
  }
});

test("deliverWorkers: needs the donation first; adds progress; the last one starts the building", () => {
  const s = startBuild(fresh(), { actor: "leader", era: "liberation", building: "field_hospital", x: 53, y: 50, now: NOW });
  if (!s.ok) throw new Error("setup");
  const need = ALLIANCE_BUILDINGS.field_hospital.workers;
  {
    const e = ex("workers wait for the donation");
    e(deliverWorkers(s.state, "field_hospital", need, NOW), "too early").toEqual({ ok: false, reason: "not_ready" });
  }
  const ready = finish(s.state, "field_hospital", NOW - 1);
  {
    const e = ex("bad strength is refused");
    const fresh2 = donate(s.state, "field_hospital", ALLIANCE_BUILDINGS.field_hospital.donation, rich);
    if (!fresh2.ok) throw new Error("setup");
    for (const bad of [0, -5, 1.5, Number.NaN, Number.POSITIVE_INFINITY]) e(deliverWorkers(fresh2.state, "field_hospital", bad, NOW), `strength ${bad}`).toEqual({ ok: false, reason: "bad_amount" });
  }
  {
    const e = ex("partial progress, then the building time runs, extra is not kept");
    const fresh2 = donate(s.state, "field_hospital", ALLIANCE_BUILDINGS.field_hospital.donation, rich);
    if (!fresh2.ok) throw new Error("setup");
    const half = deliverWorkers(fresh2.state, "field_hospital", 10, NOW);
    e(half.ok && half.state.builds[0]?.workers, "half").toBe(10);
    e(half.ok && half.manned, "not all there").toBe(false);
    e(half.ok && half.state.builds[0]?.finishAt, "nobody builds yet").toBeNull();
    const over = deliverWorkers(half.ok ? half.state : fresh2.state, "field_hospital", 1e6, NOW + 5);
    e(over.ok && over.added, "added only what was needed").toBe(need - 10);
    e(over.ok && over.manned, "all there").toBe(true);
    if (!over.ok) throw new Error("setup");
    const at = NOW + 5 + siteNeeds(s.site).ms;
    e(over.state.builds[0], "at work").toMatchObject({ finishAt: at, completedAt: null });
    e(finishBuild(over.state, "field_hospital", at - 1), "not before its time").toBe(over.state);
    e(finishBuild(over.state, "field_hospital", at + 999).builds[0], "stands since they finished").toMatchObject({ level: 1, completedAt: at, finishAt: null });
    const late = deliverWorkers(over.state, "field_hospital", 5, NOW + 50);
    e(late.ok && late.state.builds[0]?.finishAt, "one who comes late changes nothing").toBe(at);
  }
  {
    const e = ex("a finished build takes no more workers");
    e(deliverWorkers(ready, "field_hospital", 1, NOW), "done").toEqual({ ok: false, reason: "build_done" });
    e(deliverWorkers(fresh(), "field_hospital", 1, NOW), "no build").toEqual({ ok: false, reason: "no_build" });
  }
});


test("workers wanted: the need less delivered and on the way, never below zero", () => {
  const b = startBuild(fresh(), { actor: "leader", era: "liberation", building: "field_hospital", x: 50, y: 52, now: NOW });
  if (!b.ok) throw new Error("setup");
  const site = b.site;
  const need = ALLIANCE_BUILDINGS.field_hospital.workers;
  const e = ex("workers still wanted");
  e(workersWanted(site, 0)).toBe(need);
  e(workersWanted(site, 10)).toBe(need - 10);
  e(workersWanted({ ...site, workers: 5 }, 5)).toBe(need - 10);
  e(workersWanted(site, need + 50)).toBe(0);
  e(workersWanted(site, Number.NaN)).toBe(need);
  e(workersWanted(site, -3)).toBe(need);
});

test("claimed tiles: other alliances' territory and build spots, not the own alliance's", () => {
  const other = fresh({ hq: { x: 20, y: 20 }, builds: [] });
  const claimed = claimedTiles([other]);
  const e = ex("claimed tiles");
  e(claimed.has(tileKey(20, 20))).toBe(true);
  e(claimed.has(tileKey(20 + ALLIANCE_LEVELS[0]!.hqRadius, 20))).toBe(true);
  e(claimed.has(tileKey(40, 40))).toBe(false);
  const withBuild = fresh({ hq: { x: 20, y: 20 }, builds: [{ building: "command_post", x: 40, y: 40, donated: mapResources(() => 0), workers: 0, startedAt: NOW, completedAt: null }] });
  e(claimedTiles([withBuild]).has(tileKey(40, 40)), "an unfinished build claims its spot").toBe(true);
  e(claimedTiles([]).size).toBe(0);
});
