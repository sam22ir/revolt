import { test } from "vitest";
import { ZERO_TROOPS } from "../src/index.ts";
import { addTroops, fightNpc, NPC_LEVELS, resolveBattle, seededRng, TROOPS, ZERO_RESOURCES, type Troops } from "../src/index.ts";
import { ex } from "./helpers.ts";

const t = (infantry: number): Troops => ({ ...ZERO_TROOPS, infantry });
const LOOT = { food: 300, materiel: 200, funds: 100, support: 0, water: 0, fuel: 0 };

test("seededRng: same seed same sequence, fixed known values", () => {
  {
    const e = ex("same seed, same sequence; different seed, different sequence");
    const a = seededRng(42);
    const b = seededRng(42);
    const c = seededRng(43);
    const sa = [a(), a(), a()];
    e([b(), b(), b()], "same seed").toEqual(sa);
    e([c(), c(), c()], "different seed").not.toEqual(sa);
    for (const v of sa) e(v >= 0 && v < 1, `range ${v}`).toBe(true);
  }

  {
    const r = seededRng(1);
    ex("known values stay fixed across engines and refactors")([r(), r()].map((v) => v.toFixed(8))).toEqual(["0.62707394", "0.00273572"]);
  }
});

test("resolveBattle: determinism, conservation, loot, defeat, round limit", () => {
  {
    const a = resolveBattle(t(38), t(26), LOOT, 123456);
    const b = resolveBattle(t(38), t(26), LOOT, 123456);
    ex("is deterministic: same forces and seed give the same result")(b).toEqual(a);
  }

  {
    const results = new Set<string>();
    for (let seed = 0; seed < 50; seed++) results.add(JSON.stringify(resolveBattle(t(14), t(10), LOOT, seed).attackerSurvivors));
    ex("different seeds can change the result")(results.size).toBeGreaterThan(1);
  }

  {
    const e = ex("conserves the attacking force: survivors + wounded + lost = sent");
    for (let seed = 0; seed < 30; seed++) {
      const sent = t(31);
      const r = resolveBattle(sent, t(26), LOOT, seed);
      e(addTroops(addTroops(r.attackerSurvivors, r.attackerWounded), r.attackerLost), `seed ${seed} sum`).toEqual(sent);
      e(r.attackerLost.infantry, `seed ${seed} lost<=wounded`).toBeLessThanOrEqual(r.attackerWounded.infantry);
    }
  }

  {
    const e = ex("losses are mostly wounded");
    const r = resolveBattle(t(50), t(75), LOOT, 7);
    const wounded = r.attackerWounded.infantry;
    const lost = r.attackerLost.infantry;
    e(wounded, "wounded").toBeGreaterThan(0);
    e(lost, "lost < wounded").toBeLessThan(wounded);
  }

  {
    const e = ex("victory needs every defender cleared; loot is capped by survivors' carry");
    const r = resolveBattle(t(40), t(7), LOOT, 1);
    e(r.victory, "victory").toBe(true);
    const carry = r.attackerSurvivors.infantry * TROOPS.infantry.carry;
    const looted = r.loot.food + r.loot.materiel + r.loot.funds + r.loot.support;
    e(looted, "looted <= min(carry, 600)").toBeLessThanOrEqual(Math.min(carry, 600));
    e(looted, "looted > 0").toBeGreaterThan(0);
  }

  {
    const e = ex("a defeat brings no loot");
    const r = resolveBattle(t(3), t(75), LOOT, 1);
    e(r.victory, "defeat").toBe(false);
    e(r.loot, "no loot").toEqual(ZERO_RESOURCES);
  }

  {
    const e = ex("never runs more than the round limit, and stops early when a side is gone");
    e(resolveBattle(t(1), t(1000), LOOT, 1).rounds.length, "round limit").toBeLessThanOrEqual(4);
    e(resolveBattle(t(1000), t(1), LOOT, 1).rounds, "early stop").toHaveLength(1);
  }
});

test("fightNpc: starting infantry vs level 1, unknown level, every level has defenders and loot", () => {
  {
    let wins = 0;
    for (let seed = 0; seed < 20; seed++) if (fightNpc(t(10), 1, seed).outcome.result === "victory") wins++;
    ex("10 starting infantry beat a level-1 patrol for most seeds")(wins).toBeGreaterThanOrEqual(15);
  }

  ex("an unknown level means the target is gone: everyone comes home")(fightNpc(t(5), 99, 1).outcome).toMatchObject({
    result: "target_gone",
    survivors: t(5),
  });

  {
    const e = ex("every NPC level has defenders and loot");
    NPC_LEVELS.forEach((def, i) => {
      e(def.defenders.infantry > 0, `level ${i + 1} defenders`).toBe(true);
      e(def.loot.food, `level ${i + 1} loot`).toBeGreaterThan(0);
    });
  }
});
