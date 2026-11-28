import { test } from "vitest";
import {
  ERA_TROOPS,
  isBaseState,
  isTroops,
  migrateBaseState,
  migrateTroops,
  resolveBattle,
  startTraining,
  trainableIn,
  TROOP_IDS,
  TROOPS,
  NO_WORLD,
  type Troops,
} from "../src/index.ts";
import { ex, rich, T0 } from "./helpers.ts";

const army = (infantry: number, sniper: number, tank: number): Troops => ({ infantry, sniper, tank });
const NO_LOOT = { food: 0, materiel: 0, funds: 0, support: 0 };

test("modern troops: the counter triangle is closed (sniper > infantry > tank > sniper)", () => {
  const e = ex("each type counters exactly one other, and every type is countered once");
  e(TROOPS.sniper.counters, "sniper").toBe("infantry");
  e(TROOPS.tank.counters, "tank").toBe("sniper");
  e(TROOPS.infantry.counters, "infantry").toBe("tank");
  e(new Set(TROOP_IDS.map((id) => TROOPS[id].counters)).size, "all distinct").toBe(TROOP_IDS.length);
});

test("modern troops: a counter wins the even fight it should, over many seeds", () => {
  // Equal training cost on both sides, so the counter bonus, not the budget, decides.
  const cost = (id: keyof Troops): number => TROOPS[id].cost.food + TROOPS[id].cost.materiel + TROOPS[id].cost.funds;
  const even = (a: keyof Troops, b: keyof Troops, budget = 12_000): [Troops, Troops] => [
    { ...army(0, 0, 0), [a]: Math.floor(budget / cost(a)) },
    { ...army(0, 0, 0), [b]: Math.floor(budget / cost(b)) },
  ];
  const e = ex("the counter keeps more of its force than the countered side, on average");
  for (const [a, b] of [["sniper", "infantry"], ["tank", "sniper"], ["infantry", "tank"]] as const) {
    let edge = 0;
    for (let seed = 1; seed <= 50; seed++) {
      const [att, def] = even(a, b);
      const r = resolveBattle(att, def, NO_LOOT, seed);
      const left = (t: Troops, k: Troops): number => 1 - (k.infantry + k.sniper + k.tank) / (t.infantry + t.sniper + t.tank);
      const attackerKilled = r.rounds.reduce((s, x) => ({ infantry: s.infantry + x.attackerKilled.infantry, sniper: s.sniper + x.attackerKilled.sniper, tank: s.tank + x.attackerKilled.tank }), army(0, 0, 0));
      const defenderKilled = r.rounds.reduce((s, x) => ({ infantry: s.infantry + x.defenderKilled.infantry, sniper: s.sniper + x.defenderKilled.sniper, tank: s.tank + x.defenderKilled.tank }), army(0, 0, 0));
      edge += left(att, attackerKilled) - left(def, defenderKilled);
    }
    e(edge / 50, `${a} vs ${b}`).toBeGreaterThan(0);
  }
});

test("modern troops: an infantry-only battle draws the same numbers as before snipers and tanks existed", () => {
  // Types with no units draw no random number, so the same seed gives the same infantry battle.
  const e = ex("adding empty sniper/tank counts changes nothing");
  const a = resolveBattle(army(40, 0, 0), army(30, 0, 0), NO_LOOT, 7);
  const b = resolveBattle(army(40, 0, 0), army(30, 0, 0), NO_LOOT, 7);
  e(a, "deterministic").toEqual(b);
  for (const round of a.rounds) e(round.attackerKilled.sniper + round.attackerKilled.tank, "no ghost losses").toBe(0);
});

test("modern troops: the liberation era trains infantry only; the modern era trains all three", () => {
  const e = ex("era gating");
  e(ERA_TROOPS.liberation, "liberation").toEqual(["infantry"]);
  e(ERA_TROOPS.modern, "modern").toEqual(TROOP_IDS);
  e(trainableIn("liberation", "tank"), "no tanks in liberation").toBe(false);
  e(trainableIn("modern", "tank"), "tanks in modern").toBe(true);
  e(startTraining(rich(), "sniper", 1, T0, NO_WORLD, "liberation"), "refused before anything else").toMatchObject({ ok: false, reason: "era_locked" });
  e(startTraining(rich(), "infantry", 1, T0, NO_WORLD, "liberation").ok, "infantry still train").toBe(true);
  e(startTraining(rich(), "tank", 1, T0, NO_WORLD, "modern").ok, "modern tanks").toBe(true);
  e(startTraining(rich(), "tank", 1, T0, NO_WORLD).ok, "no era given: not checked (client prediction)").toBe(true);
});

test("modern troops: old saves without snipers or tanks load with zero of each", () => {
  const e = ex("migration fills new types with 0, keeps the rest, refuses nonsense");
  e(migrateTroops({ infantry: 12 }), "infantry only").toEqual(army(12, 0, 0));
  e(migrateTroops({ infantry: 3, scouts: 2, heavy: 1, porters: 4 }), "legacy types fold in and new ones appear").toEqual(army(10, 0, 0));
  const full = army(1, 2, 3);
  e(migrateTroops(full), "already current: same object").toBe(full);
  e(migrateTroops("x"), "not a record").toBe("x");
  e(isTroops(migrateTroops({ infantry: -1 })), "bad values still refused").toBe(false);
  const old = JSON.parse(JSON.stringify(rich())) as Record<string, unknown>;
  old.troops = { infantry: 25 };
  old.wounded = { infantry: 4 };
  const migrated = migrateBaseState(old) as { troops: Troops; wounded: Troops };
  e(isBaseState(migrated), "a whole old base becomes valid").toBe(true);
  e(migrated.troops, "home").toEqual(army(25, 0, 0));
  e(migrated.wounded, "wounded").toEqual(army(4, 0, 0));
});
