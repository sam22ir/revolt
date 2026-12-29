import { describe, expect, test } from "vitest";
import {
  createBaseState,
  isBaseState,
  NO_WORLD,
  orderSweep,
  settleSweeps,
  stringSeed,
  sweepForce,
  sweepMoveCost,
  sweepPlanFor,
  sweepView,
  sweepWarningMs,
  SWEEP_FIRST_CALM_MS,
  SWEEP_MIN_HQ,
  SWEEP_MOVED_CALM_MS,
  SWEEP_WINDOW_MS,
  upcomingSweep,
  ZERO_TROOPS,
  type BaseState,
  type SweepPlan,
} from "../src/index.ts";

const T0 = Date.UTC(2027, 0, 4);
const ID = "account-7";
const camp = (over: Partial<BaseState> = {}, hq = 4): BaseState => {
  const s = createBaseState(T0);
  return {
    ...s,
    levels: { ...s.levels, hq, watchtower: 1 },
    resources: { food: 3000, materiel: 3000, funds: 3000, support: 100, water: 0, fuel: 0 },
    troops: { ...ZERO_TROOPS, infantry: 120 },
    sweep: { settledWindow: Math.floor(T0 / SWEEP_WINDOW_MS), calmUntil: 0, order: null, survived: 0, beaten: 0 },
    ...over,
  };
};
const ctx = (now: number) => ({ now, world: NO_WORLD, accountId: ID });
const nextPlan = (s: BaseState): SweepPlan => {
  for (let w = Math.floor(T0 / SWEEP_WINDOW_MS) + 1; ; w++) {
    const p = sweepPlanFor(stringSeed(ID), w, s.levels);
    if (p !== null) return p;
  }
};

describe("army sweeps", () => {
  test("a small camp is left alone, and a camp that has just grown gets time first", () => {
    const small = settleSweeps(camp({ sweep: undefined }, SWEEP_MIN_HQ - 1), ctx(T0));
    expect(small).toMatchObject({ reports: [], changed: false });
    expect(small.state.sweep).toBeUndefined();
    const grown = settleSweeps(camp({ sweep: undefined }), ctx(T0));
    expect(grown.changed).toBe(true);
    expect(grown.state.sweep?.calmUntil).toBe(T0 + SWEEP_FIRST_CALM_MS);
    expect(isBaseState(grown.state)).toBe(true);
  });

  test("the lookouts see it in time, and a higher tower sees it sooner", () => {
    const s = camp();
    const p = nextPlan(s);
    expect(upcomingSweep(s, ctx(p.warnAt - 1))).toBeNull();
    expect(upcomingSweep(s, ctx(p.warnAt))?.window).toBe(p.window);
    expect(upcomingSweep(s, ctx(p.arriveAt))).toBeNull();
    expect(sweepWarningMs(5)).toBeGreaterThan(sweepWarningMs(1));
    expect(sweepView(s, ctx(p.warnAt))).toMatchObject({ choice: null, force: { infantry: sweepForce(4) } });
  });

  test("defending with enough fighters beats it and pays; with too few the stores are searched and days of quiet follow", () => {
    for (const [infantry, result] of [[200, "victory"], [10, "defeat"]] as const) {
      const s = camp({ troops: { ...ZERO_TROOPS, infantry } });
      const p = nextPlan(s);
      const ordered = orderSweep(s, "defend", ctx(p.warnAt));
      expect(ordered.ok).toBe(true);
      const done = settleSweeps(ordered.state, ctx(p.arriveAt + 1));
      expect(done.reports).toHaveLength(1);
      expect(done.reports[0]).toMatchObject({ result, sweep: { choice: "defend" }, at: p.arriveAt });
      expect(done.state.sweep).toMatchObject({ survived: 1, beaten: result === "victory" ? 1 : 0, order: null });
      const total = done.state.troops.infantry + done.state.wounded.infantry + done.reports[0]!.lost.infantry;
      expect(total).toBe(infantry);
      if (result === "defeat") expect(done.reports[0]!.sweep!.stolen.food).toBeGreaterThan(0);
      else expect(done.reports[0]!.loot.support).toBeGreaterThan(0);
      // Reading again changes nothing.
      expect(settleSweeps(done.state, ctx(p.arriveAt + 2))).toMatchObject({ reports: [], changed: false });
    }
  });

  test("a camp with no order hides: nobody is hurt and less is lost than in a lost fight", () => {
    const s = camp({ troops: { ...ZERO_TROOPS, infantry: 10 } });
    const p = nextPlan(s);
    const hid = settleSweeps(s, ctx(p.arriveAt + 1));
    expect(hid.reports[0]).toMatchObject({ result: "target_gone", sweep: { choice: "hide" } });
    expect(hid.state.troops.infantry).toBe(10);
    const view = sweepView(s, ctx(p.warnAt))!;
    expect(view.hideLoss.food).toBeLessThan(view.defeatLoss.food);
    expect(view.hideLoss.food).toBeGreaterThan(0);
  });

  test("moving is paid at once, loses nothing and buys quiet days", () => {
    const s = camp();
    const p = nextPlan(s);
    const moved = orderSweep(s, "move", ctx(p.warnAt));
    expect(moved.ok).toBe(true);
    expect(moved.state.sweep).toMatchObject({ survived: 1, calmUntil: p.warnAt + SWEEP_MOVED_CALM_MS });
    expect(upcomingSweep(moved.state, ctx(p.warnAt + 1))).toBeNull();
    const after = settleSweeps(moved.state, ctx(p.warnAt + SWEEP_MOVED_CALM_MS));
    expect(after.reports).toEqual([]);
    expect(orderSweep({ ...s, lastUpdated: p.warnAt, resources: { ...s.resources, funds: sweepMoveCost(4).funds - 1 } }, "move", ctx(p.warnAt))).toMatchObject({ ok: false, reason: "insufficient" });
    expect(orderSweep(s, "hide", ctx(T0))).toMatchObject({ ok: false, reason: "no_sweep" });
  });

  test("a month away costs at most the last two days' sweeps, and a clock gone back does nothing", () => {
    const away = settleSweeps(camp(), ctx(T0 + 30 * SWEEP_WINDOW_MS));
    expect(away.reports.length).toBeLessThanOrEqual(2);
    expect(settleSweeps(away.state, ctx(T0))).toMatchObject({ reports: [], changed: false });
  });
});
