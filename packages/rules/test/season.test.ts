import { describe, expect, test } from "vitest";
import {
  advance, assaultDamage, assaultReadyAt, ASSAULT_REST_MS, ASSAULT_TRIP_MS, capitalPosture, capitalWalls, CAPITAL_LEAST, contestPrize, CONTEST_LEAST, CONTEST_PRIZES, DAY_MS, isBaseState, NO_WORLD, POSTURES, season, SEASON_ANCHOR, SEASON_MS, SEASON_STEPS,
  seasonAt, seasonPhase, seasonReward, seasonStep, startAssault, totalTroops, ZERO_TROOPS, type BaseState,
} from "../src/index.ts";
import { base } from "./helpers.ts";

const T = season(0).capitalAt + 1000;
const army = { ...ZERO_TROOPS, infantry: 100, scout: 40, saboteur: 40 };
const camp = (over: Partial<BaseState> = {}): BaseState => ({ ...base({ troops: army, ...over }), lastUpdated: T });
const go = (s: BaseState, now = T, troops = army) => startAssault(s, `a${now}`, troops, null, "assault", now, NO_WORLD);

describe("seasons", () => {
  test("they follow one another without a gap, and there is none before the first", () => {
    expect(new Date(SEASON_ANCHOR).getUTCDay()).toBe(1);
    expect(seasonAt(SEASON_ANCHOR - 1)).toBeNull();
    expect(seasonAt(SEASON_ANCHOR)!.index).toBe(0);
    for (const i of [0, 1, 7]) expect(season(i).endsAt).toBe(season(i + 1).startsAt);
    expect(seasonAt(SEASON_ANCHOR + SEASON_MS * 3 - 1)!.index).toBe(2);
  });

  test("the phases in order, with and without a fall", () => {
    const s = season(1);
    expect(seasonPhase(SEASON_ANCHOR - 5, null)).toBe("before");
    expect([s.startsAt, s.capitalAt - 1, s.capitalAt, s.closesAt - 1, s.closesAt, s.endsAt - 1].map((t) => seasonPhase(t, null))).toEqual(["regions", "regions", "capital", "capital", "truce", "truce"]);
    expect(seasonPhase(s.capitalAt + 10, s.capitalAt + 10)).toBe("free");
    expect(seasonPhase(s.capitalAt + 9, s.capitalAt + 10), "a clock behind").toBe("capital");
  });

  test("walls grow with the players and shrink with the regions held, within limits", () => {
    expect(capitalWalls(0, 0)).toBe(CAPITAL_LEAST);
    expect(capitalWalls(100, 0)).toBeGreaterThan(capitalWalls(50, 0));
    expect(capitalWalls(100, 10)).toBeLessThan(capitalWalls(100, 0));
    expect(capitalWalls(100, 99)).toBe(capitalWalls(100, 30));
  });

  test("the garrison stands another way from day to day, the same all day", () => {
    const seen = new Set(Array.from({ length: 30 }, (_, i) => capitalPosture(SEASON_ANCHOR + i * DAY_MS)));
    expect(seen.size).toBe(POSTURES.length);
    expect(capitalPosture(SEASON_ANCHOR)).toBe(capitalPosture(SEASON_ANCHOR + DAY_MS - 1));
  });

  test("an attack costs some fighters, rests the camp, and everyone else is home soon", () => {
    const r = go(camp());
    if (!r.ok) throw new Error(r.reason);
    expect(r.damage).toBeGreaterThan(100);
    expect(r.state.troops).toEqual(ZERO_TROOPS);
    expect(isBaseState(JSON.parse(JSON.stringify(r.state)))).toBe(true);
    expect(go(r.state, T + ASSAULT_REST_MS - 1)).toMatchObject({ ok: false, reason: "resting" });
    const home = advance(r.state, T + ASSAULT_TRIP_MS, NO_WORLD);
    expect(home.marches).toEqual([]);
    expect(totalTroops(home.troops) + totalTroops(home.wounded) + totalTroops(r.lost)).toBe(180);
    expect(home.beaten ?? [], "it is no rung of the ladder").toEqual([]);
    expect(home.heroes.gear, "and leaves no equipment").toBeUndefined();
    expect(assaultReadyAt(home)).toBe(T + ASSAULT_REST_MS);
    expect(go(home, T + ASSAULT_REST_MS, { ...ZERO_TROOPS, infantry: 10 }).ok).toBe(true);
    expect(go(camp(), T, ZERO_TROOPS)).toMatchObject({ ok: false, reason: "no_troops" });
    expect(go(camp({ troops: ZERO_TROOPS }))).toMatchObject({ ok: false, reason: "not_enough_troops" });
  });

  test("ten times the army is not ten times the harm", () => {
    expect(assaultDamage(1000) / assaultDamage(100)).toBeCloseTo(Math.sqrt(10), 1);
    expect(assaultDamage(-5)).toBe(0);
  });

  test("steps pay more the higher they are", () => {
    expect(seasonStep(0)).toBe(-1);
    expect(seasonReward(49)).toBeNull();
    SEASON_STEPS.forEach((s, i) => expect(seasonStep(s.points)).toBe(i));
  });
});

test("the contest pays by place, and only those who were in it", () => {
  expect(contestPrize(1, CONTEST_LEAST - 1)).toBeNull();
  expect(contestPrize(0, 9999)).toBeNull();
  expect(contestPrize(1, CONTEST_LEAST)).toBe(CONTEST_PRIZES[0]);
  expect(contestPrize(50, CONTEST_LEAST)).toBe(CONTEST_PRIZES.at(-1));
});
