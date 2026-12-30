import { describe, expect, test } from "vitest";
import {
  addGear, advance, GEAR_EFFECT, GEAR_SLOTS, gearFound, heroBattleModifier, heroStat, isBaseState, mergeGear, NO_WORLD, parseGearId, recruitHero, settleMarch, snapshotHeroes, startMarch, takeOffGear, wearGear,
  ZERO_RESOURCES, ZERO_TROOPS, type BaseState, type GearId,
} from "../src/index.ts";
import { base, T0, withHeroes } from "./helpers.ts";

const foot = (infantry: number) => ({ ...ZERO_TROOPS, infantry });
const camp = (...pieces: GearId[]): BaseState => pieces.reduce(addGear, withHeroes(base({ troops: foot(200) }), { column_commander: { level: 1, shards: 0 }, trail_scout: { level: 1, shards: 0 } }));
const ok = (r: ReturnType<typeof wearGear>): BaseState => {
  if (!r.ok) throw new Error(r.reason);
  return r.state;
};

describe("equipment", () => {
  test("ids are strict", () => {
    expect(parseGearId("cloak_3")).toEqual({ slot: "cloak", grade: 3 });
    for (const bad of ["cloak", "cloak_0", "cloak_6", "cloak_1.5", "cloak_01", "hat_1", "cloak_1_1", 3, null]) expect(parseGearId(bad), String(bad)).toBeNull();
  });

  test("a grade is always better than the one before", () => {
    for (const s of GEAR_SLOTS) GEAR_EFFECT[s].values.forEach((v, i, all) => expect(v).toBeGreaterThan(all[i - 1] ?? 0));
  });

  test("putting on swaps with the chest, taking off returns it", () => {
    const worn = ok(wearGear(camp("cloak_1", "cloak_2"), "trail_scout", "cloak_1"));
    expect(worn.heroes.gear).toEqual({ chest: { cloak_2: 1 }, worn: { trail_scout: { cloak: 1 } } });
    const swapped = ok(wearGear(worn, "trail_scout", "cloak_2"));
    expect(swapped.heroes.gear).toEqual({ chest: { cloak_1: 1 }, worn: { trail_scout: { cloak: 2 } } });
    expect(ok(takeOffGear(swapped, "trail_scout", "cloak")).heroes.gear).toEqual({ chest: { cloak_1: 1, cloak_2: 1 }, worn: { trail_scout: {} } });
    expect(isBaseState(JSON.parse(JSON.stringify(swapped)))).toBe(true);
    expect(wearGear(camp(), "trail_scout", "cloak_1")).toMatchObject({ ok: false, reason: "no_piece" });
    expect(wearGear(camp("cloak_1"), "first_ashore", "cloak_1")).toMatchObject({ ok: false, reason: "not_owned" });
    expect(takeOffGear(camp(), "trail_scout", "boots")).toMatchObject({ ok: false, reason: "nothing_worn" });
  });

  test("a new recruit does not cost the chest", () => {
    const s = { ...camp("cloak_1"), levels: { ...base().levels, hero_hall: 5 }, resources: { ...ZERO_RESOURCES, funds: 5000 } };
    const r = recruitHero(s, T0, () => 0, NO_WORLD, "algeria");
    if (!r.ok) throw new Error(r.reason);
    expect(r.state.heroes.gear).toEqual({ chest: { cloak_1: 1 }, worn: {} });
  });

  test("three become one better, never past the best", () => {
    expect(ok(mergeGear(camp("boots_1", "boots_1", "boots_1", "boots_1"), "boots_1")).heroes.gear!.chest).toEqual({ boots_1: 1, boots_2: 1 });
    expect(mergeGear(camp("boots_1", "boots_1"), "boots_1")).toMatchObject({ ok: false, reason: "too_few" });
    expect(mergeGear(camp("boots_5", "boots_5", "boots_5"), "boots_5")).toMatchObject({ ok: false, reason: "top_grade" });
  });

  test("what they wear counts on the march, as it was when they left", () => {
    const s = ok(wearGear(ok(wearGear(ok(wearGear(camp("dagger_5", "cloak_5", "boots_5"), "trail_scout", "dagger_5")), "trail_scout", "cloak_5")), "trail_scout", "boots_5"));
    const loadout = { lead: "trail_scout", deputies: [] } as const;
    const bare = snapshotHeroes(camp().heroes, loadout);
    const dressed = snapshotHeroes(s.heroes, loadout);
    expect(bare.gear).toBeUndefined();
    expect(heroBattleModifier(dressed).attack.infantry - heroBattleModifier(bare).attack.infantry).toBeCloseTo(0.16);
    expect(heroBattleModifier(bare).damageTaken - heroBattleModifier(dressed).damageTaken).toBeCloseTo(0.12);
    expect(heroStat(dressed, "speed") - heroStat(bare, "speed")).toBeCloseTo(0.26);
    const out = startMarch(s, { id: "m", target: { npcId: "n", level: 1, x: 1, y: 1 }, from: { x: 0, y: 0 }, troops: foot(10), departAt: T0, arriveAt: T0 + 1, returnAt: T0 + 2 }, T0, NO_WORLD, loadout);
    if (!out.ok) throw new Error(out.reason);
    expect(takeOffGear(out.state, "trail_scout", "boots")).toMatchObject({ ok: false, reason: "hero_busy" });
    expect(isBaseState(JSON.parse(JSON.stringify(out.state)))).toBe(true);
  });

  test("victories leave pieces: about a third of them, garrisons always, and never a defeat", () => {
    const ids = Array.from({ length: 1000 }, (_, i) => `march-${i}`);
    const found = ids.filter((id) => gearFound(id, 3, "victory") !== null).length;
    expect(found).toBeGreaterThan(240);
    expect(found).toBeLessThan(360);
    expect(ids.every((id) => gearFound(id, 5, "victory") !== null)).toBe(true);
    expect(ids.some((id) => gearFound(id, 5, "defeat") !== null)).toBe(false);
    expect(new Set(ids.map((id) => gearFound(id, 5, "victory")!.split("_")[0])).size).toBe(GEAR_SLOTS.length);
    expect(ids.some((id) => gearFound(id, 14, "victory")?.endsWith("_3"))).toBe(true);
  });

  test("the find comes home with the march, once", () => {
    const out = startMarch(camp(), { id: "march-1", target: { npcId: "n", level: 5, x: 1, y: 1 }, from: { x: 0, y: 0 }, troops: foot(10), departAt: T0, arriveAt: T0 + 1000, returnAt: T0 + 2000 }, T0, NO_WORLD);
    if (!out.ok) throw new Error(out.reason);
    const won = settleMarch(out.state, "march-1", { result: "victory", survivors: foot(10), wounded: ZERO_TROOPS, lost: ZERO_TROOPS, loot: ZERO_RESOURCES }).state;
    expect(advance(won, T0 + 1999, NO_WORLD).heroes.gear).toBeUndefined();
    const home = advance(won, T0 + 9e9, NO_WORLD);
    expect(home.heroes.gear!.chest).toEqual({ [gearFound("march-1", 5, "victory")!]: 1 });
    expect(advance(home, T0 + 9.1e9, NO_WORLD).heroes.gear).toEqual(home.heroes.gear);
  });
});
