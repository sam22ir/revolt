import { describe, expect, test } from "vitest";
import { battleOdds, combineModifiers, fightNpc, heroBattleModifier, heroStat, NIGHT_WAIT_MS, NO_BATTLE_MODIFIER, planMarch, POSTURE_WEIGHTS, postureOf, POSTURES, TACTIC_MATCH, tacticModifier, TACTICS, tacticWaitMs, ZERO_TROOPS, type MarchHeroes, type NpcKind } from "../src/index.ts";

const infantry = (n: number) => ({ ...ZERO_TROOPS, infantry: n });
const led = (lead: MarchHeroes["lead"], ...deputies: MarchHeroes["deputies"][number][]): MarchHeroes => ({ lead, deputies, levels: Object.fromEntries([lead, ...deputies].map((id) => [id, 1])) });

describe("tactics", () => {
  test("every posture has exactly one tactic that beats it and one that fails against it", () => {
    for (const p of POSTURES) expect(TACTICS.map((t) => TACTIC_MATCH[t][p]).sort()).toEqual(["even", "strong", "weak"]);
    for (const t of TACTICS) expect(POSTURES.map((p) => TACTIC_MATCH[t][p]).sort()).toEqual(["even", "strong", "weak"]);
  });

  test("a target's posture is fixed by its id and follows its kind's weights", () => {
    for (const kind of Object.keys(POSTURE_WEIGHTS) as NpcKind[]) {
      const seen = { moving: 0, camped: 0, dug_in: 0 };
      for (let i = 0; i < 2000; i++) seen[postureOf(`id-${i}`, kind)] += 1;
      POSTURES.forEach((p, i) => expect(Math.abs(seen[p] / 20 - POSTURE_WEIGHTS[kind][i]!)).toBeLessThan(5));
      expect(postureOf("abc", kind)).toBe(postureOf("abc", kind));
    }
  });

  test("the right choice turns a fight that is lost by numbers alone, and the wrong one loses an even fight", () => {
    // Against the 125 of the first garrison.
    const chance = (troops: number, m = NO_BATTLE_MODIFIER) => battleOdds(infantry(troops), 5, m)!.winRate;
    expect(chance(114)).toBeLessThan(0.2);
    expect(chance(114, tacticModifier("night", "camped"))).toBeGreaterThan(0.9);
    expect(chance(128, tacticModifier("assault", "camped"))).toBeLessThan(0.2);
    expect(tacticModifier(undefined, "camped")).toBe(NO_BATTLE_MODIFIER);
  });

  test("only a night attack waits, and only once", () => {
    expect(TACTICS.map(tacticWaitMs)).toEqual([0, 0, NIGHT_WAIT_MS]);
    const day = planMarch({ x: 0, y: 0 }, { x: 10, y: 0 }, infantry(5), 1000);
    const night = planMarch({ x: 0, y: 0 }, { x: 10, y: 0 }, infantry(5), 1000, 0, NIGHT_WAIT_MS);
    expect(night.arriveAt - day.arriveAt).toBe(NIGHT_WAIT_MS);
    expect(night.returnAt - day.returnAt).toBe(NIGHT_WAIT_MS);
  });
});

describe("heroes with a job", () => {
  test("a tactic skill counts only when the march fights that way", () => {
    const h = led("radio_operator");
    expect(heroBattleModifier(h).attack.infantry).toBe(1);
    expect(heroBattleModifier(h, "ambush").attack.infantry).toBe(1);
    expect(heroBattleModifier(h, "night").attack.infantry).toBeCloseTo(1.45);
  });

  test("a nurse brings back more of the fallen, and never makes more than fell", () => {
    const plain = fightNpc(infantry(100), 2, 7).outcome;
    const nursed = fightNpc(infantry(100), 2, 7, heroBattleModifier(led("mountain_nurse"))).outcome;
    expect(nursed.lost.infantry).toBeLessThan(plain.lost.infantry);
    for (const o of [plain, nursed]) expect(o.survivors.infantry + o.wounded.infantry + o.lost.infantry).toBe(100);
    expect(fightNpc(infantry(100), 2, 7, { ...NO_BATTLE_MODIFIER, care: 9 }).outcome.lost.infantry).toBe(0);
  });

  test("a smuggler carries more home, and a messenger walks faster", () => {
    const loot = (h?: MarchHeroes) => Object.values(fightNpc(infantry(40), 2, 3, heroBattleModifier(h)).outcome.loot).reduce((a, b) => a + b, 0);
    expect(loot(led("border_smuggler"))).toBeGreaterThan(loot() * 1.4);
    expect(heroStat(led("city_messenger"), "speed")).toBeCloseTo(0.4);
    expect(heroStat(led("mountain_guide", "city_messenger"), "speed")).toBeCloseTo(0.1);
    expect(heroStat(undefined, "speed")).toBe(0);
  });

  test("combining keeps care and carry, and adds nothing where there is none", () => {
    const m = combineModifiers(heroBattleModifier(led("mountain_nurse")), tacticModifier("night", "camped"));
    expect(m.care).toBeCloseTo(0.55);
    expect(m.carry).toBeUndefined();
    expect(combineModifiers(NO_BATTLE_MODIFIER, NO_BATTLE_MODIFIER)).toEqual(NO_BATTLE_MODIFIER);
  });
});
