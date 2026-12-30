import { describe, expect, it } from "vitest";
import { armyFor, fight, matchup, mixedArmy, unitCost } from "../tools/battle-sim.ts";
import { TROOPS } from "../src/data/troops.ts";
import { COMBAT_TROOP_IDS } from "../src/troop-id.ts";

const BUDGET = 5000;
const SEEDS = 40;

const MODERN = ["infantry", "sniper", "tank"] as const;

describe("modern troop balance (equal resource cost)", () => {
  it("the counter triangle holds: snipers beat infantry, tanks beat snipers, infantry beat tanks", () => {
    expect(matchup("sniper", "infantry", BUDGET, SEEDS).aWinRate).toBeGreaterThan(0.75);
    expect(matchup("tank", "sniper", BUDGET, SEEDS).aWinRate).toBeGreaterThan(0.75);
    expect(matchup("infantry", "tank", BUDGET, SEEDS).aWinRate).toBeGreaterThan(0.75);
  });

  it("no type wins against both others", () => {
    for (const a of MODERN) {
      const wins = MODERN.filter((b) => b !== a && matchup(a, b, BUDGET, SEEDS).aWinRate > 0.5);
      expect(wins).toHaveLength(1);
    }
  });

  it("an even mix is not dominant: it does not crush every single-type army", () => {
    const even = mixedArmy({ infantry: 1 / 3, scout: 0, saboteur: 0, sniper: 1 / 3, tank: 1 / 3 }, BUDGET);
    const rates = MODERN.map((id) => fight(even, armyFor(id, BUDGET), SEEDS));
    expect(Math.min(...rates)).toBeLessThan(0.75);
    expect(Math.max(...rates)).toBeGreaterThan(0.25);
  });

  it("a unit's strength per cost stays within 25% of infantry's (attack x hp / cost squared)", () => {
    const power = (id: (typeof MODERN)[number]): number => (TROOPS[id].attack * TROOPS[id].hp) / unitCost(id) ** 2;
    for (const id of ["sniper", "tank"] as const) expect(Math.abs(power(id) / power("infantry") - 1)).toBeLessThan(0.25);
  });
});
