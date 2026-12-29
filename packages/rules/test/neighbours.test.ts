import { expect, test } from "vitest";
import {
  befriend,
  CALL_LEVELS,
  callLevel,
  grownAt,
  helpsGiven,
  NEIGHBOUR_CAMPS,
  NEIGHBOUR_CAMPS_LEAST,
  neighbourCount,
  neighbourFighters,
  neighbourLevel,
  neighbourParty,
  neighbourTarget,
  fightNpc,
  standing,
} from "../src/index.ts";
import { base, DAY, HOUR, T0 } from "./helpers.ts";

test("a camp grows with time and stops at the top; time going back takes nothing", () => {
  expect(neighbourLevel(0)).toBe(1);
  expect(grownAt(0, T0, T0 + 16 * HOUR)).toBe(8);
  expect(neighbourLevel(grownAt(0, T0, T0 + 16 * HOUR))).toBe(2);
  expect(neighbourLevel(grownAt(0, T0, T0 + 1000 * DAY))).toBe(10);
  expect(grownAt(450, T0, T0 + DAY)).toBe(450);
  expect(grownAt(30, T0, T0 - DAY)).toBe(30);
});

test("a camp only marches on what it can beat", () => {
  for (let level = 1; level <= 10; level++) {
    const target = neighbourTarget(level);
    const party = neighbourParty(level, target);
    expect(party.infantry).toBeLessThanOrEqual(neighbourFighters(level));
    for (const seed of [1, 2, 3]) expect(fightNpc(party, target, seed).outcome.result, `level ${level} on ${target}`).toBe("victory");
  }
});

test("players' camps take the neighbours' place, and calls suit the player", () => {
  expect(neighbourCount(0)).toBe(NEIGHBOUR_CAMPS);
  expect(neighbourCount(20)).toBe(NEIGHBOUR_CAMPS - 10);
  expect(neighbourCount(1000)).toBe(NEIGHBOUR_CAMPS_LEAST);
  CALL_LEVELS.forEach(([lo, hi], i) => {
    expect(callLevel(i + 1, 0)).toBe(lo);
    expect(callLevel(i + 1, 0.9999)).toBe(hi);
  });
  expect(callLevel(99, 0)).toBe(CALL_LEVELS[3]![0]);
});

test("standing grows with every time the player came", () => {
  let s = base();
  expect(standing(helpsGiven(s, 2))).toBe(0);
  for (let i = 0; i < 3; i++) s = befriend(s, 2);
  expect(helpsGiven(s, 2)).toBe(3);
  expect(helpsGiven(s, 1)).toBe(0);
  expect([0, 1, 2, 3, 10, 25, 999].map(standing)).toEqual([0, 1, 1, 2, 3, 4, 4]);
});
