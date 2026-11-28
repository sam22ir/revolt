import { describe, expect, it } from "vitest";
import { carryCapacity, COMBAT_TROOP_IDS, eraTrainsTroop, migrateTroops, TROOP_IDS, TROOPS, COUNTER_BONUS, ZERO_TROOPS } from "../src/index.ts";

describe("troop types by era", () => {
  it("liberation trains infantry only, modern trains all", () => {
    expect(eraTrainsTroop("liberation", "infantry")).toBe(true);
    expect(eraTrainsTroop("liberation", "sniper")).toBe(false);
    expect(eraTrainsTroop("liberation", "tank")).toBe(false);
    for (const t of TROOP_IDS) expect(eraTrainsTroop("modern", t)).toBe(true);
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
