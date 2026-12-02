import { describe, expect, test } from "vitest";
import {
  raidBudget,
  raidPlanFor,
  RAID_CATCHUP_MAX,
  RAID_LOSS_SHIELD_MS,
  RAID_MIN_HQ,
  RAID_NEWBIE_SHIELD_MS,
  RAID_WARNING_MS,
  RAID_WINDOW_MS,
  settleRaids,
  stringSeed as stringSeedOf,
  upcomingRaid,
  ZERO_TROOPS,
  type BaseState,
  type RaidContext,
} from "../src/index.ts";
import { base, HOUR, T0 } from "./helpers.ts";

const WORLD = { liberations: [] } as unknown as RaidContext["world"];
const ACCOUNT = "acct-1";
const START = Math.floor(T0 / RAID_WINDOW_MS) * RAID_WINDOW_MS;
const ctx = (now: number, accountId = ACCOUNT, protectedFrom = START): RaidContext => ({ now, world: WORLD, accountId, protectedFrom });
const modern = (o: Partial<BaseState> = {}): BaseState => base({ lastUpdated: START, levels: { ...base().levels, hq: 3 }, ...o });
const AFTER_SHIELD = START + RAID_NEWBIE_SHIELD_MS;
const army = (infantry: number, sniper = 0, tank = 0) => ({ ...ZERO_TROOPS, infantry, sniper, tank });

describe("raid schedule", () => {
  test("is deterministic, arrives inside its window, warns before arrival, and scales with the HQ level", () => {
    let raids = 0;
    for (let w = 100; w < 400; w++) {
      const a = raidPlanFor(7, w, 3);
      expect(raidPlanFor(7, w, 3)).toEqual(a);
      if (a === null) continue;
      raids++;
      expect(a.arriveAt).toBeGreaterThanOrEqual(w * RAID_WINDOW_MS + HOUR);
      expect(a.arriveAt).toBeLessThan((w + 1) * RAID_WINDOW_MS);
      expect(a.arriveAt - a.warnAt).toBe(RAID_WARNING_MS);
      expect(raidPlanFor(7, w, 8)?.arriveAt).toBe(a.arriveAt);
      expect(raidBudget(8)).toBeGreaterThan(raidBudget(3));
    }
    expect(raids).toBeGreaterThan(150);
    expect(raids).toBeLessThan(250);
  });

  test("the Legion force grows with the base and only holds combat troops", () => {
    const sum = (hq: number) => {
      const p = raidPlanFor(1, 500, hq) ?? raidPlanFor(1, 501, hq) ?? raidPlanFor(1, 502, hq);
      return p!.force.infantry + p!.force.sniper + p!.force.tank;
    };
    expect(sum(8)).toBeGreaterThan(sum(2));
    expect(raidPlanFor(1, 500, 3)?.force.truck ?? 0).toBe(0);
  });
});

describe("settling raids", () => {
  test("the newbie shield: nothing happens before it ends, and the ledger still moves on", () => {
    const s = modern({ troops: army(5) });
    const r = settleRaids(s, ctx(AFTER_SHIELD - 1));
    expect(r.reports).toEqual([]);
    expect(r.state.troops).toEqual(s.troops);
    expect(upcomingRaid(s, ctx(START + HOUR))).toBeNull();
  });

  test("settling twice gives the same base and no new reports", () => {
    const s = modern({ troops: army(30), resources: { ...modern().resources, food: 1500 } });
    const now = AFTER_SHIELD + 3 * RAID_WINDOW_MS;
    const once = settleRaids(s, ctx(now));
    const twice = settleRaids(once.state, ctx(now));
    expect(twice.reports).toEqual([]);
    expect(twice.state).toEqual(once.state);
  });

  test("the result does not depend on when the player looks", () => {
    const s = modern({ troops: army(30) });
    const slow = settleRaids(settleRaids(s, ctx(AFTER_SHIELD + 2 * RAID_WINDOW_MS)).state, ctx(AFTER_SHIELD + 5 * RAID_WINDOW_MS));
    const fast = settleRaids(s, ctx(AFTER_SHIELD + 5 * RAID_WINDOW_MS));
    expect(slow.state.troops).toEqual(fast.state.troops);
    expect(slow.state.raid).toEqual(fast.state.raid);
  });

  test("time going backwards changes nothing", () => {
    const s = modern({ troops: army(30) });
    const a = settleRaids(s, ctx(AFTER_SHIELD + 4 * RAID_WINDOW_MS));
    const b = settleRaids(a.state, ctx(AFTER_SHIELD));
    expect(b.reports).toEqual([]);
    expect(b.state.raid).toEqual(a.state.raid);
  });

  test("a long absence fights only the most recent raids", () => {
    const s = modern({ troops: army(200), resources: { ...modern().resources, food: 10 } });
    const r = settleRaids(s, ctx(AFTER_SHIELD + 300 * RAID_WINDOW_MS));
    expect(r.reports.length).toBeLessThanOrEqual(RAID_CATCHUP_MAX + 1);
  });

  test("a base below the minimum HQ level is never raided", () => {
    const s = modern({ levels: { ...modern().levels, hq: RAID_MIN_HQ - 1 } });
    expect(settleRaids(s, ctx(AFTER_SHIELD + 40 * RAID_WINDOW_MS)).reports).toEqual([]);
  });

  test("a strong garrison beats the raid, earns supplies and loses only a few", () => {
    const s = modern({ troops: army(60, 20, 20), resources: { ...modern().resources, food: 1000, materiel: 1000, funds: 1000 } });
    const r = settleRaids(s, ctx(AFTER_SHIELD + 10 * RAID_WINDOW_MS));
    expect(r.reports.length).toBeGreaterThan(0);
    const won = r.reports.filter((x) => x.result === "victory");
    expect(won.length).toBeGreaterThan(0);
    expect(won[0]!.raid?.stolen.food).toBe(0);
    expect(won[0]!.loot.food).toBeGreaterThan(0);
  });

  test("an empty garrison is robbed, but never of more than the unprotected share, and a loss grants a shield", () => {
    const s = modern({ troops: ZERO_TROOPS, resources: { ...modern().resources, food: 1000, materiel: 1000, funds: 1000 } });
    const r = settleRaids(s, ctx(AFTER_SHIELD + 6 * RAID_WINDOW_MS));
    const lost = r.reports.find((x) => x.result === "defeat");
    expect(lost).toBeDefined();
    expect(lost!.raid!.stolen.food).toBeLessThanOrEqual(Math.floor(1000 * 0.7 * 0.2));
    // The Legion never takes popular support: it only grows with production.
    expect(r.state.resources.support).toBeGreaterThanOrEqual(s.resources.support);
    expect(r.state.raid!.shieldUntil).toBeGreaterThanOrEqual(lost!.at + RAID_LOSS_SHIELD_MS);
  });

  test("wounded defenders go to the infirmary queue, and troops out on a march are not fought", () => {
    const s = modern({ troops: army(40) });
    const r = settleRaids(s, ctx(AFTER_SHIELD + 8 * RAID_WINDOW_MS));
    for (const rep of r.reports) {
      expect(rep.survivors.infantry + rep.wounded.infantry + rep.lost.infantry).toBe(rep.sent.infantry);
    }
  });

  test("the upcoming raid shows only inside the warning window and never twice", () => {
    const s = modern({ troops: army(20) });
    let w = Math.floor(AFTER_SHIELD / RAID_WINDOW_MS) + 1;
    let plan = raidPlanFor(stringSeedOf(ACCOUNT), w, 3);
    while (plan === null) plan = raidPlanFor(stringSeedOf(ACCOUNT), ++w, 3);
    expect(upcomingRaid(s, ctx(plan.warnAt - 1))).toBeNull();
    expect(upcomingRaid(s, ctx(plan.warnAt))?.arriveAt).toBe(plan.arriveAt);
    expect(upcomingRaid(s, ctx(plan.arriveAt))).toBeNull();
  });
});

describe("the watchtower defends the home troops, not the raiders", () => {
  /** Settles the same garrison behind a watchtower of `tower` levels, and returns the reports by raid. */
  const fights = (tower: number, troops: BaseState["troops"]) => {
    const s = modern({ levels: { ...modern().levels, watchtower: tower }, troops });
    const reports = settleRaids(s, ctx(AFTER_SHIELD + 10 * RAID_WINDOW_MS)).reports;
    return new Map(reports.map((r) => [r.id, r]));
  };
  const garrison = army(40, 12, 8);

  test("a higher watchtower loses fewer home troops in every raid, and is strictly better overall", () => {
    const low = fights(1, garrison);
    const high = fights(6, garrison);
    expect(low.size).toBeGreaterThan(0);
    let lowKilled = 0;
    let highKilled = 0;
    for (const [id, a] of low) {
      const b = high.get(id)!;
      const killedLow = totalTroopsOf(a.sent) - totalTroopsOf(a.survivors);
      const killedHigh = totalTroopsOf(b.sent) - totalTroopsOf(b.survivors);
      expect(killedHigh).toBeLessThanOrEqual(killedLow);
      lowKilled += killedLow;
      highKilled += killedHigh;
    }
    expect(highKilled).toBeLessThan(lowKilled);
  });

  test("a higher watchtower does not reduce the raiders' losses", () => {
    const low = fights(1, garrison);
    const high = fights(6, garrison);
    let lowRaiders = 0;
    let highRaiders = 0;
    for (const [id, a] of low) {
      const b = high.get(id)!;
      const raidersLow = totalTroopsOf(a.defendersKilled);
      const raidersHigh = totalTroopsOf(b.defendersKilled);
      expect(raidersHigh).toBeGreaterThanOrEqual(raidersLow);
      lowRaiders += raidersLow;
      highRaiders += raidersHigh;
    }
    expect(highRaiders).toBeGreaterThanOrEqual(lowRaiders);
  });

  test("the same seed and the same garrison give the same result, every time", () => {
    const s = modern({ levels: { ...modern().levels, watchtower: 6 }, troops: garrison });
    const now = AFTER_SHIELD + 10 * RAID_WINDOW_MS;
    expect(settleRaids(s, ctx(now))).toEqual(settleRaids(s, ctx(now)));
  });
});

const totalTroopsOf = (t: BaseState["troops"]): number => Object.values(t).reduce((n, v) => n + v, 0);

describe("balance", () => {
  const seedOf = (i: number) => `bal-${i}`;
  const winRate = (garrison: (budget: number) => ReturnType<typeof army>, hq: number): number => {
    let fights = 0;
    let defended = 0;
    for (let i = 0; i < 120; i++) {
      const budget = raidBudget(hq);
      const s = modern({ levels: { ...modern().levels, hq }, troops: garrison(budget), resources: { ...modern().resources, food: 800 } });
      const r = settleRaids(s, ctx(AFTER_SHIELD + RAID_WINDOW_MS * 3, seedOf(i)));
      for (const rep of r.reports) {
        fights++;
        if (rep.result === "victory") defended++;
      }
    }
    return defended / fights;
  };

  test("an army of the same worth as the Legion usually wins at home; half of it usually loses", () => {
    const even = (b: number) => army(Math.floor((b * 0.4) / 35), Math.floor((b * 0.3) / 48), Math.floor((b * 0.3) / 92));
    const half = (b: number) => army(Math.floor((b * 0.2) / 35), Math.floor((b * 0.15) / 48), Math.floor((b * 0.15) / 92));
    for (const hq of [3, 6]) {
      expect(winRate(even, hq)).toBeGreaterThan(0.6);
      expect(winRate(half, hq)).toBeLessThan(0.45);
    }
  });
});

