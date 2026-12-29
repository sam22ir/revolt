import { describe, expect, test } from "vitest";
import { bestHeroes, bestMarch, bestTactic, BEST_WIN_RATE, NPC_LEVELS, tacticMatch, ZERO_TROOPS, type BaseState } from "../src/index.ts";
import { base, T0, withHeroes } from "./helpers.ts";

const home = (infantry: number, s: BaseState = base()): BaseState => ({ ...s, troops: { ...ZERO_TROOPS, infantry } });
const roster = withHeroes(base(), {
  mountain_guide: { level: 3, shards: 0 },
  city_messenger: { level: 5, shards: 0 },
  line_breaker: { level: 1, shards: 0 },
  hill_commander: { level: 1, shards: 0 },
});

describe("the march the lookouts advise", () => {
  test("uses the plan the target is weakest to", () => {
    for (const p of ["moving", "camped", "dug_in"] as const) expect(tacticMatch(bestTactic(p), p)).toBe("strong");
    expect(bestMarch(home(50), "algeria", 1, "camped")?.tactic).toBe("night");
  });

  test("wins comfortably when there are enough fighters, and does not empty the camp for a patrol", () => {
    for (const d of NPC_LEVELS.slice(0, 15)) {
      const best = bestMarch(home(5000), "algeria", d.level, "dug_in")!;
      expect(best.odds!.winRate, `level ${d.level}`).toBeGreaterThanOrEqual(BEST_WIN_RATE);
      expect(best.troops.infantry, `level ${d.level}`).toBeLessThanOrEqual(best.needed * 3);
      expect(best.troops.infantry).toBeGreaterThan(best.needed);
    }
  });

  test("sends everyone when the target is too strong, and says how many it takes", () => {
    const best = bestMarch(home(20), "algeria", 10, "camped")!;
    expect(best.troops.infantry).toBe(20);
    expect(best.odds!.winRate).toBe(0);
    expect(best.needed).toBeGreaterThan(300);
  });

  test("nobody home: no troops and no odds, still the number needed", () => {
    const best = bestMarch(home(0), "algeria", 2, "camped")!;
    expect(best.troops).toEqual(ZERO_TROOPS);
    expect(best.odds).toBeNull();
    expect(best.needed).toBeGreaterThan(5);
  });

  test("the heroes suit the plan: the line breaker leads an assault, not a night attack", () => {
    expect(bestHeroes(roster, "algeria", "assault")?.lead).toBe("line_breaker");
    expect(bestHeroes(roster, "algeria", "night")?.lead).toBe("hill_commander");
    const l = bestHeroes(roster, "algeria", "assault")!;
    expect(new Set([l.lead, ...l.deputies]).size).toBe(3);
  });

  test("heroes lower the number needed; a hero who is away stays away", () => {
    const alone = bestMarch(home(5000), "algeria", 8, "dug_in")!;
    const led = bestMarch(home(5000, roster), "algeria", 8, "dug_in")!;
    expect(led.needed).toBeLessThan(alone.needed);
    const away: BaseState = { ...roster, marches: [{ id: "m", target: { npcId: "n", level: 1, x: 1, y: 1 }, from: { x: 0, y: 0 }, troops: ZERO_TROOPS, departAt: T0, arriveAt: T0 + 1, returnAt: T0 + 2, outcome: null, heroes: { lead: "line_breaker", deputies: [], levels: {} } }] };
    expect(bestHeroes(away, "algeria", "assault")?.lead).not.toBe("line_breaker");
    expect(bestHeroes(base(), "algeria", "assault")).toBeNull();
  });

  test("a level no target has", () => {
    expect(bestMarch(home(10), "algeria", 99, "camped")).toBeNull();
  });
});
