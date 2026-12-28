import { describe, expect, test } from "vitest";
import {
  answerTale,
  checkDailyClaim,
  checkFortClaim,
  createBaseState,
  dailyIdsFor,
  dailyMissions,
  daysOfWeek,
  FORT_PARTS,
  fallenParts,
  fortDamage,
  isBaseState,
  missionWeek,
  NO_WORLD,
  TALE_IDS,
  taleOf,
  TALES,
  taleWaiting,
  weeklyGoals,
  type BaseState,
  type TaleId,
} from "../src/index.ts";

const T0 = Date.UTC(2027, 0, 4);
const camp = (): BaseState => ({ ...createBaseState(T0), levels: { ...createBaseState(T0).levels, hq: 3 }, resources: { food: 900, materiel: 900, funds: 900, support: 50, water: 0, fuel: 0 } });
const input = (day: number, accountId = "a1") => ({ accountId, day, now: T0, world: NO_WORLD, background: "algeria" as const });

describe("missions that take turns", () => {
  test("no mission comes back the next day, and each day has four", () => {
    for (let d = 20000; d < 20010; d++) {
      expect(new Set(dailyIdsFor(d)).size).toBe(4);
      expect(dailyIdsFor(d).filter((id) => dailyIdsFor(d + 1).includes(id))).toEqual([]);
    }
  });

  test("a mission not offered today cannot be claimed", () => {
    const today = dailyIdsFor(20000);
    const other = dailyIdsFor(20001)[0]!;
    const list = dailyMissions({ upgrades_started: 9, troops_trained: 99, npc_victories: 9, helps_given: 9, strong_tactics: 9, harvests_started: 9, village_visits: 9, hero_levels: 9 }, new Set(), false, today);
    expect(checkDailyClaim(list, today[0])).toBeNull();
    expect(checkDailyClaim(list, other)).toBe("unknown_mission");
  });

  test("a week is seven days in a row, each day in one week", () => {
    for (let d = 20000; d < 20020; d++) {
      expect(daysOfWeek(missionWeek(d))).toContain(d);
      expect(daysOfWeek(missionWeek(d))).toHaveLength(7);
    }
    expect(new Date(daysOfWeek(missionWeek(20000))[0]! * 86_400_000).getUTCDay()).toBe(0);
  });

  test("weekly goals count, stop at the target and remember claims", () => {
    const g = weeklyGoals({ npc_victories: 50 }, new Set(["weekly_build"]));
    expect(g[0]).toMatchObject({ id: "weekly_fight", progress: 20, done: true, claimed: false });
    expect(g[1]).toMatchObject({ claimed: true, done: false });
    expect(checkDailyClaim(g, "weekly_fight")).toBeNull();
  });
});

describe("camp stories", () => {
  test("all twelve are told before one comes back, in each account's own order", () => {
    const round = Array.from({ length: TALE_IDS.length }, (_, i) => taleOf("a1", 24000 + i));
    expect(new Set(round).size).toBe(TALE_IDS.length);
    expect(round).not.toEqual(Array.from({ length: TALE_IDS.length }, (_, i) => taleOf("a2", 24000 + i)));
  });

  test("one answer a day, paid first, and the same answer always turns out the same", () => {
    for (let day = 24000; day < 24000 + TALE_IDS.length; day++) {
      const id = taleOf("a1", day) as TaleId;
      for (const o of TALES[id].options) {
        const r = answerTale(camp(), o.id, input(day));
        expect(r.ok).toBe(true);
        expect(isBaseState(r.state)).toBe(true);
        expect(r.state.tale).toMatchObject({ day, id, option: o.id, told: 1 });
        expect(o.outcomes.map((x) => x.id)).toContain(r.state.tale!.outcome);
        expect(answerTale(camp(), o.id, input(day)).state).toEqual(r.state);
        expect(taleWaiting(r.state, "a1", day)).toBeNull();
        expect(answerTale(r.state, o.id, input(day))).toMatchObject({ ok: false, reason: "no_tale" });
        expect(taleWaiting(r.state, "a1", day + 1)).not.toBeNull();
      }
    }
  });

  test("a price that cannot be paid, an unknown choice and a camp too small are refused", () => {
    const day = Array.from({ length: 12 }, (_, i) => 24000 + i).find((d) => taleOf("a1", d) === "last_flour")!;
    const poor = { ...camp(), resources: { ...camp().resources, food: 10 } };
    expect(answerTale(poor, "share", input(day))).toMatchObject({ ok: false, reason: "insufficient" });
    expect(answerTale(camp(), "nope", input(day))).toMatchObject({ ok: false, reason: "unknown_option" });
    expect(answerTale({ ...camp(), levels: { ...camp().levels, hq: 1 } }, "share", input(day))).toMatchObject({ ok: false, reason: "no_tale" });
  });
});

describe("the great fort", () => {
  const won = { result: "victory", target: { kind: "outpost", level: 3, x: 0, y: 0 } } as const;
  test("only victories over the army count, and the right tactic counts more", () => {
    expect(fortDamage(won)).toBe(30);
    expect(fortDamage({ ...won, tactic: "night", posture: "camped" })).toBe(45);
    expect(fortDamage({ ...won, tactic: "assault", posture: "camped" })).toBe(30);
    expect(fortDamage({ ...won, result: "defeat" })).toBe(0);
    expect(fortDamage({ ...won, target: { ...won.target, kind: null } })).toBe(0);
  });

  test("parts fall in order, and only those who helped are paid, once", () => {
    expect(fallenParts(FORT_PARTS.gate.at)).toEqual(["wire", "gate"]);
    expect(checkFortClaim(299, 10, new Set(), "wire")).toBe("not_fallen");
    expect(checkFortClaim(300, 0, new Set(), "wire")).toBe("no_part_in_it");
    expect(checkFortClaim(300, 10, new Set(), "wire")).toBeNull();
    expect(checkFortClaim(300, 10, new Set(["wire"]), "wire")).toBe("already_claimed");
  });
});
