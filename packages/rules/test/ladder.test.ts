import { describe, expect, test } from "vitest";
import {
  advance,
  battleOdds,
  isBaseState,
  isFirstWin,
  MAX_TARGET_LEVEL,
  nextRung,
  NO_WORLD,
  NPC_COUNT_BY_LEVEL,
  NPC_LEVELS,
  npcWorth,
  storageCap,
  STRONGHOLD_LEVEL,
  topBeaten,
  ZERO_RESOURCES,
  ZERO_TROOPS,
  type BaseState,
  type MarchOutcome,
  type MarchState,
} from "../src/index.ts";
import { base, HOUR, MIN, T0, withHeroes } from "./helpers.ts";

const won: MarchOutcome = { result: "victory", survivors: { ...ZERO_TROOPS, infantry: 10 }, wounded: ZERO_TROOPS, lost: ZERO_TROOPS, loot: ZERO_RESOURCES };
const march = (id: string, level: number, returnAt: number, outcome: MarchOutcome | null = won, extra: Partial<MarchState> = {}): MarchState => ({
  id, target: { npcId: `n-${id}`, level, x: 1, y: 1 }, from: { x: 0, y: 0 }, troops: { ...ZERO_TROOPS, infantry: 10 }, departAt: T0, arriveAt: T0 + MIN, returnAt, outcome, ...extra,
});
const out = (...marches: MarchState[]): BaseState => base({ levels: { ...base().levels, hq: 10 }, marches });

describe("the ladder's table", () => {
  test("fifteen levels, each stronger and worth more loot than the last of its kind, a garrison at every fifth", () => {
    expect(NPC_LEVELS).toHaveLength(MAX_TARGET_LEVEL + 1);
    expect(NPC_COUNT_BY_LEVEL).toHaveLength(MAX_TARGET_LEVEL);
    NPC_LEVELS.forEach((d, i) => expect(d.level).toBe(i + 1));
    const ladder = NPC_LEVELS.slice(0, MAX_TARGET_LEVEL);
    for (let i = 1; i < ladder.length; i++) expect(ladder[i]!.defenders.infantry, `level ${i + 1}`).toBeGreaterThan(ladder[i - 1]!.defenders.infantry);
    for (const d of ladder) {
      expect(d.kind === "garrison", `level ${d.level}`).toBe(d.level % 5 === 0);
      expect(d.rallyOnly).toBe(false);
      expect(d.firstWin).not.toBeNull();
      expect(NPC_COUNT_BY_LEVEL[d.level - 1], `count of ${d.level}`).toBeGreaterThan(0);
    }
    expect(NPC_LEVELS[STRONGHOLD_LEVEL - 1]).toMatchObject({ kind: "fortified_line", rallyOnly: true, firstWin: null });
  });

  test("no step is a wall: from the fourth level on, the next asks for under twice the fighters", () => {
    const n = NPC_LEVELS.slice(0, MAX_TARGET_LEVEL).map((d) => d.defenders.infantry);
    for (let i = 3; i < n.length; i++) expect(n[i]! / n[i - 1]!, `level ${i + 1}`).toBeLessThan(2);
  });

  test("the battle holds its shape at the size of the last level", () => {
    const at = (n: number): number => battleOdds({ ...ZERO_TROOPS, infantry: n }, 15)!.winRate;
    expect(at(4500)).toBeLessThan(0.2);
    expect(at(6000)).toBeGreaterThan(0.8);
  });

  test("a strong target is worth more, but not fifteen times more; a level without a row counts as its number", () => {
    expect(npcWorth(1)).toBe(1);
    expect(npcWorth(15)).toBe(14);
    expect(npcWorth(9)).toBeLessThan(9);
    expect(npcWorth(40)).toBe(40);
  });
});

describe("the first victory at a level", () => {
  test("pays when the march is home, once, and marks the level", () => {
    const s = out(march("a", 1, T0 + HOUR));
    const before = advance(s, T0 + HOUR - 1, NO_WORLD);
    expect(before.beaten).toBeUndefined();
    const home = advance(s, T0 + HOUR, NO_WORLD);
    expect(home.beaten).toEqual([1]);
    expect(home.resources.support - before.resources.support).toBeGreaterThanOrEqual(NPC_LEVELS[0]!.firstWin!.resources.support);
    const again = advance({ ...home, marches: [march("b", 1, T0 + 2 * HOUR)] }, T0 + 2 * HOUR, NO_WORLD);
    const quiet = advance(home, T0 + 2 * HOUR, NO_WORLD);
    expect(again.beaten).toEqual([1]);
    expect(again.resources).toEqual(quiet.resources);
  });

  test("two marches on the same level: the first one home is the first victory", () => {
    const s = out(march("late", 2, T0 + 2 * HOUR), march("early", 2, T0 + HOUR));
    expect(isFirstWin(s, "early", won)).toBe(true);
    expect(isFirstWin(s, "late", won)).toBe(false);
    expect(advance(s, T0 + 3 * HOUR, NO_WORLD).beaten).toEqual([2]);
  });

  test("a defeat, a harvest, help for a village and a stronghold pay nothing", () => {
    const lost: MarchOutcome = { ...won, result: "defeat" };
    const s = out(march("d", 1, T0 + HOUR, lost), march("h", 2, T0 + HOUR, won, { siteId: "s" }), march("s", STRONGHOLD_LEVEL, T0 + HOUR));
    for (const m of s.marches) expect(isFirstWin(s, m.id, m.outcome!), m.id).toBe(false);
    expect(advance(s, T0 + HOUR, NO_WORLD).beaten).toBeUndefined();
  });

  test("the stores fill up to the cap, never over it, and what is over it stays", () => {
    const cap = storageCap(10);
    const s = { ...out(march("a", 15, T0 + 1)), resources: { ...ZERO_RESOURCES, food: cap.food - 5, materiel: cap.materiel + 500 } };
    const home = advance(s, T0 + 1, NO_WORLD);
    expect(home.resources.food).toBe(cap.food);
    expect(home.resources.materiel).toBe(cap.materiel + 500);
    expect(home.resources.funds).toBeGreaterThan(11_000);
  });

  test("a garrison's shards go to a hero the player owns", () => {
    const s = withHeroes(out(march("a", 5, T0 + 1)), { mountain_guide: { level: 1, shards: 2 } });
    expect(advance(s, T0 + 1, NO_WORLD).heroes.owned.mountain_guide?.shards).toBe(2 + NPC_LEVELS[4]!.firstWin!.shards);
  });

  test("the next rung is one above the highest beaten, whatever was skipped; none after the last", () => {
    expect([topBeaten({}), nextRung({})]).toEqual([0, 1]);
    expect([topBeaten({ beaten: [1, 4] }), nextRung({ beaten: [1, 4] })]).toEqual([4, 5]);
    expect(nextRung({ beaten: [MAX_TARGET_LEVEL] })).toBeNull();
  });

  test("a stored base with beaten levels is valid; one with rubbish is not", () => {
    expect(isBaseState({ ...base(), beaten: [1, 2] })).toBe(true);
    expect(isBaseState({ ...base(), beaten: ["x"] })).toBe(false);
  });
});
