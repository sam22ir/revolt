import { describe, expect, it } from "vitest";
import { eraTrainsTroop, migrateTroops, TROOP_IDS, TROOPS, COUNTER_BONUS, ZERO_TROOPS } from "../src/index.ts";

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
