import { describe, expect, test } from "vitest";
import {
  applyEraJump,
  CATCH_UP_PACK,
  CATCH_UP_WINDOW_MS,
  combineModifiers,
  ERA_JUMP_PACK,
  infantryEverywhere,
  NO_BATTLE_MODIFIER,
  resolveBattle,
  VETERAN_ATTACK_BONUS,
  veteranModifier,
  veteranShare,
  ZERO_TROOPS,
  isBaseState,
  storageCapFor,
  type MarchState,
} from "../src/index.ts";
import { base, DAY, T0 } from "./helpers.ts";

const JUMP = T0 + 14 * DAY;
const out = (infantry: number): MarchState =>
  ({ id: "m", target: { npcId: "n", level: 1, x: 1, y: 1 }, from: { x: 0, y: 0 }, troops: { ...ZERO_TROOPS, infantry }, departAt: T0, arriveAt: T0, returnAt: T0, outcome: null }) as MarchState;

describe("the jump to the modern era", () => {
  test("every infantry anywhere becomes a veteran, once", () => {
    const s = base({ troops: { ...ZERO_TROOPS, infantry: 10 }, wounded: { ...ZERO_TROOPS, infantry: 3 }, marches: [out(5)] });
    expect(infantryEverywhere(s)).toBe(18);
    const j = applyEraJump(s, JUMP, T0);
    expect(j.eraJump).toEqual({ at: JUMP, veterans: 18, catchUp: false, victories: 0 });
    expect(applyEraJump(j, JUMP + DAY, T0)).toBe(j);
  });

  test("the starter pack of water and fuel arrives, and nothing else changes", () => {
    const s = base();
    const j = applyEraJump(s, JUMP, T0);
    expect(j.resources.water).toBe(s.resources.water + ERA_JUMP_PACK.water);
    expect(j.resources.fuel).toBe(s.resources.fuel + ERA_JUMP_PACK.fuel);
    expect(j.resources.food).toBe(s.resources.food);
    expect(j.levels).toEqual(s.levels);
    expect(isBaseState(j)).toBe(true);
  });

  test("a player who joined in the last 4 days also gets the catch-up bundle", () => {
    const late = applyEraJump(base(), JUMP, JUMP - CATCH_UP_WINDOW_MS + 1);
    expect(late.eraJump?.catchUp).toBe(true);
    expect(late.resources.food).toBe(base().resources.food + CATCH_UP_PACK.food);
    expect(late.resources.water).toBe(base().resources.water + CATCH_UP_PACK.water + ERA_JUMP_PACK.water);
    const early = applyEraJump(base(), JUMP, JUMP - CATCH_UP_WINDOW_MS);
    expect(early.eraJump?.catchUp).toBe(false);
  });

  test("veterans add attack to infantry only, by their share of the infantry sent", () => {
    expect(veteranShare(0, 10)).toBe(0);
    expect(veteranShare(5, 10)).toBe(0.5);
    expect(veteranShare(50, 10)).toBe(1);
    expect(veteranShare(5, 0)).toBe(0);
    const j = applyEraJump(base({ troops: { ...ZERO_TROOPS, infantry: 10 } }), JUMP, T0);
    expect(veteranModifier(j, 10).attack.infantry).toBeCloseTo(1 + VETERAN_ATTACK_BONUS, 12);
    expect(veteranModifier(j, 20).attack.infantry).toBeCloseTo(1 + VETERAN_ATTACK_BONUS * 0.5, 12);
    expect(veteranModifier(j, 10).attack.tank).toBe(1);
    expect(veteranModifier(base(), 10)).toBe(NO_BATTLE_MODIFIER);
  });

  test("combined modifiers multiply, and veterans never change the random draws", () => {
    const a = { attack: { ...NO_BATTLE_MODIFIER.attack, infantry: 1.1 }, damageTaken: 0.9 };
    const b = { attack: { ...NO_BATTLE_MODIFIER.attack, infantry: 1.05 }, damageTaken: 1 };
    const c = combineModifiers(a, b);
    expect(c.attack.infantry).toBeCloseTo(1.155, 12);
    expect(c.damageTaken).toBeCloseTo(0.9, 12);
    const j = applyEraJump(base({ troops: { ...ZERO_TROOPS, infantry: 30 } }), JUMP, T0);
    const troops = { ...ZERO_TROOPS, infantry: 30 };
    const defenders = { ...ZERO_TROOPS, infantry: 25 };
    const plain = resolveBattle(troops, defenders, base().resources, 7);
    const vets = resolveBattle(troops, defenders, base().resources, 7, veteranModifier(j, 30));
    expect(vets.rounds.length).toBeGreaterThan(0);
    expect(vets.defenderKilled.infantry).toBeGreaterThanOrEqual(plain.defenderKilled.infantry);
  });
});

test("the gifts never push a store past its cap", () => {
  const cap = storageCapFor(base());
  const nearly = base({ resources: { food: 0, materiel: 0, funds: 0, support: 0, water: cap.water - 10, fuel: cap.fuel } });
  const j = applyEraJump(nearly, JUMP, T0);
  expect(j.resources.water).toBe(cap.water);
  expect(j.resources.fuel).toBe(cap.fuel);
  const over = applyEraJump(base({ resources: { food: 0, materiel: 0, funds: 0, support: 0, water: cap.water + 500, fuel: 0 } }), JUMP, T0);
  expect(over.resources.water).toBe(cap.water + 500);
});
