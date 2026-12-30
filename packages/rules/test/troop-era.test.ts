import { describe, expect, it } from "vitest";
import { carryCapacity, createBaseState, foldBaseToEra, foldTroopsToEra, COMBAT_TROOP_IDS, FIGHTER_IDS, eraTrainsTroop, migrateTroops, TROOP_IDS, TROOPS, COUNTER_BONUS, ZERO_TROOPS } from "../src/index.ts";

describe("troop types by era", () => {
  it("each era trains its own kinds", () => {
    for (const t of FIGHTER_IDS) expect(eraTrainsTroop("liberation", t)).toBe(true);
    expect(eraTrainsTroop("liberation", "sniper")).toBe(false);
    expect(eraTrainsTroop("liberation", "tank")).toBe(false);
    for (const t of TROOP_IDS) expect(eraTrainsTroop("modern", t)).toBe(t !== "scout" && t !== "saboteur");
  });

  it("fills missing ids with zero when a stored state only has infantry", () => {
    expect(migrateTroops({ infantry: 7 })).toEqual({ ...ZERO_TROOPS, infantry: 7 });
  });

  it("forms a counter triangle: sniper > infantry, tank > sniper, infantry > tank", () => {
    expect(TROOPS.sniper.counters).toBe("infantry");
    expect(TROOPS.tank.counters).toBe("sniper");
    expect(TROOPS.infantry.counters).toBe("tank");
    expect(COUNTER_BONUS).toBeGreaterThan(1);
  });
});

describe("transport trucks", () => {
  it("carry loot, deal no damage and are trained only in the modern era", () => {
    expect(TROOPS.truck.attack).toBe(0);
    expect(TROOPS.truck.carry).toBeGreaterThan(TROOPS.infantry.carry);
    expect(TROOPS.truck.cost.fuel).toBeGreaterThan(0);
    expect(eraTrainsTroop("liberation", "truck")).toBe(false);
    expect(eraTrainsTroop("modern", "truck")).toBe(true);
  });

  it("add their carry to a march but do not count as fighters", () => {
    expect(carryCapacity({ ...ZERO_TROOPS, infantry: 10, truck: 2 })).toBe(10 * TROOPS.infantry.carry + 2 * TROOPS.truck.carry);
    expect(COMBAT_TROOP_IDS).not.toContain("truck");
  });
});

describe("folding to the era", () => {
  it("turns snipers, tanks and trucks into infantry in the first era, one for one", () => {
    expect(foldTroopsToEra({ ...ZERO_TROOPS, infantry: 5, scout: 4, sniper: 2, tank: 1, truck: 3 }, "liberation")).toEqual({ ...ZERO_TROOPS, infantry: 11, scout: 4 });
    expect(foldTroopsToEra({ ...ZERO_TROOPS, infantry: 5, scout: 4, saboteur: 1 }, "modern")).toEqual({ ...ZERO_TROOPS, infantry: 10 });
  });
  it("leaves the modern era and infantry-only counts alone", () => {
    const t = { ...ZERO_TROOPS, infantry: 5, sniper: 2, tank: 1, truck: 3 };
    expect(foldTroopsToEra(t, "modern")).toBe(t);
    const i = { ...ZERO_TROOPS, infantry: 5 };
    expect(foldTroopsToEra(i, "liberation")).toBe(i);
  });
  it("folds a base's home troops, wounded, training and healing", () => {
    const base = { ...createBaseState(0), troops: { ...ZERO_TROOPS, infantry: 1, sniper: 1 }, wounded: { ...ZERO_TROOPS, tank: 2 }, training: { troop: "tank", count: 3, startedAt: 0, endsAt: 9 } };
    const out = foldBaseToEra(base as never, "liberation");
    expect(out.troops.infantry).toBe(2);
    expect(out.wounded.infantry).toBe(2);
    expect(out.training?.troop).toBe("infantry");
    expect(foldBaseToEra(out, "liberation")).toBe(out);
  });
});
