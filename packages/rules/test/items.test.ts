import { describe, expect, test } from "vitest";
import {
  addItems,
  addParcel,
  bestItems,
  CRATE_EVERY_MS,
  DAILY_GIFTS,
  giftsView,
  giftsWaiting,
  grantReward,
  isBaseState,
  ITEM_IDS,
  ITEMS,
  JOB_KINDS,
  MAX_ITEM_HELD,
  MAX_PARCELS,
  NO_WORLD,
  openGift,
  parseItemCounts,
  PRODUCTS,
  SPEED_WORKS_ON,
  startUpgrade,
  thanksFor,
  useItems,
  WELCOME_PARCEL,
  type BaseState,
} from "../src/index.ts";
import { base, DAY, HOUR, MIN, rich, T0 } from "./helpers.ts";

const upgrading = (minutes: number, building: "hq" | "farm" = "hq"): BaseState => base({ queue: { building, toLevel: 3, startedAt: T0, endsAt: T0 + minutes * MIN } });
const input = (day: number, now: number) => ({ day, now, world: NO_WORLD, background: "algeria" as const });

describe("speed-ups from the bag", () => {
  test("they shorten the job they are for, the command post's too, and only what is needed is spent", () => {
    const s = addItems(upgrading(70), { any_60: 2, build_15: 3, heal_60: 1 });
    const r = useItems(s, "upgrade", { any_60: 2, build_15: 1 }, T0, NO_WORLD);
    expect(r.ok && r.appliedMs).toBe(70 * MIN);
    if (!r.ok) return;
    // An hour, then ten minutes are left: the second hour finishes it and the quarter stays.
    expect(r.used).toEqual({ any_60: 2 });
    expect(r.state.items).toEqual({ build_15: 3, heal_60: 1 });
    expect(r.state.queue?.endsAt).toBe(T0);
    expect(isBaseState(r.state)).toBe(true);
  });

  test("refusals: the wrong kind, more than the bag holds, nothing running, nothing chosen", () => {
    const s = addItems(upgrading(70), { any_5: 1, heal_60: 1 });
    const why = (r: ReturnType<typeof useItems>) => (r.ok ? "" : r.reason);
    expect(why(useItems(s, "upgrade", { heal_60: 1 }, T0, NO_WORLD))).toBe("wrong_item");
    expect(why(useItems(s, "upgrade", { any_5: 2 }, T0, NO_WORLD))).toBe("too_few_items");
    expect(why(useItems(s, "healing", { heal_60: 1 }, T0, NO_WORLD))).toBe("no_speedup_job");
    expect(why(useItems(s, "upgrade", {}, T0, NO_WORLD))).toBe("too_few_items");
    // Finished an hour ago, and the clock put back before the job began: neither spends anything.
    expect(why(useItems(s, "upgrade", { any_5: 1 }, T0 + 2 * HOUR, NO_WORLD))).toBe("no_speedup_job");
    expect(useItems({ ...s, lastUpdated: T0 + 70 * MIN }, "upgrade", { any_5: 1 }, T0, NO_WORLD).ok).toBe(false);
  });

  test("the best pick finishes the job with the least waste, or gives all it can", () => {
    expect(bestItems({ any_60: 5, any_15: 5, any_5: 5, any_1: 9 }, "upgrade", 97 * MIN)).toEqual({ any_60: 1, any_15: 2, any_5: 1, any_1: 2 });
    expect(bestItems({ any_60: 1 }, "upgrade", 10 * MIN)).toEqual({ any_60: 1 });
    // Its own kind goes before the one that fits everything.
    expect(bestItems({ any_15: 1, build_15: 1 }, "upgrade2", 15 * MIN)).toEqual({ build_15: 1 });
    expect(bestItems({ any_5: 2, train_5: 4 }, "study", HOUR)).toEqual({ any_5: 2 });
    expect(bestItems({}, "study", HOUR)).toEqual({});
  });

  test("every job has its speed-ups, counts are read strictly, the bag has a limit, and no product gives any", () => {
    for (const job of JOB_KINDS) expect(ITEM_IDS.filter((id) => SPEED_WORKS_ON[ITEMS[id].kind].includes(job)).length).toBeGreaterThanOrEqual(6);
    expect(parseItemCounts({ any_5: 2 })).toEqual({ any_5: 2 });
    for (const bad of [null, [], {}, { gold: 1 }, { any_5: 0 }, { any_5: 1.5 }, { any_5: -1 }, { any_5: "2" }]) expect(parseItemCounts(bad)).toBeNull();
    expect(addItems(addItems(base(), { any_5: 990 }), { any_5: 50 }).items).toEqual({ any_5: MAX_ITEM_HELD });
    expect(Object.values(PRODUCTS).every((p) => p.grants.items === undefined)).toBe(true);
    expect(grantReward(rich(), { items: { any_60: 1 } }, T0, NO_WORLD).items).toEqual({ any_60: 1 });
  });

  test("a job begun and sped up frees the builders", () => {
    const started = startUpgrade(addItems(rich(), { build_180: 4 }), "farm", T0, NO_WORLD);
    if (!started.ok) throw new Error(started.reason);
    const r = useItems(started.state, "upgrade", { build_180: 1 }, T0 + 1, NO_WORLD);
    expect(r.ok).toBe(true);
    expect(startUpgrade(r.state, "armory", T0 + 2, NO_WORLD).ok).toBe(true);
  });
});

describe("gifts", () => {
  test("a base that never had one finds the welcome parcel, today's gift and a crate", () => {
    const v = giftsView(base(), 100);
    expect(v.parcels.map((p) => p.reward)).toEqual([WELCOME_PARCEL]);
    expect(giftsWaiting(base(), 100, T0)).toBe(3);
    const r = openGift(base(), { gift: "parcel", id: "welcome" }, input(100, T0));
    expect(r.ok && r.state.items?.any_60).toBe(1);
    expect(openGift(r.state, { gift: "parcel", id: "welcome" }, input(100, T0)).ok).toBe(false);
    expect(isBaseState(r.state)).toBe(true);
  });

  test("one gift a day, seven in a row whatever days were missed, and none for going back in time", () => {
    let s = rich();
    for (let i = 0; i < 9; i++) {
      const day = 100 + i * 3;
      expect(giftsView(s, day).daily).toMatchObject({ index: i % 7, ready: true });
      const r = openGift(s, { gift: "daily" }, input(day, T0 + i * DAY));
      expect(r.ok && r.reward).toEqual(DAILY_GIFTS[i % 7]);
      s = r.state;
      expect(giftsView(s, day).daily).toMatchObject({ index: i % 7, ready: false });
      expect(openGift(s, { gift: "daily" }, input(day - 1, T0 + i * DAY)).ok).toBe(false);
    }
  });

  test("a crate fills again after its hours, and a clock put back does not fill it early", () => {
    const first = openGift(rich(), { gift: "crate" }, input(100, T0));
    expect(first.ok).toBe(true);
    expect(openGift(first.state, { gift: "crate" }, input(100, T0 + CRATE_EVERY_MS - 1)).ok).toBe(false);
    expect(openGift(first.state, { gift: "crate" }, input(100, T0 - DAY)).ok).toBe(false);
    const later = openGift(first.state, { gift: "crate" }, input(130, T0 + 30 * DAY));
    expect(later.ok && later.reward).not.toEqual(first.ok && first.reward);
    expect(openGift(later.state, { gift: "crate" }, input(130, T0 + 30 * DAY + 1)).ok).toBe(false);
  });

  test("a parcel comes once however often it is sent, and the oldest makes room", () => {
    const parcel = (i: number) => ({ id: `p${i}`, from: "neighbour" as const, camp: 1, ally: 0, at: T0 + i, reward: thanksFor(3) });
    let s = addParcel(addParcel(base(), parcel(0)), parcel(0));
    expect(s.gifts?.parcels.map((p) => p.id)).toEqual(["welcome", "p0"]);
    for (let i = 1; i < 30; i++) s = addParcel(s, parcel(i));
    expect(s.gifts?.parcels.length).toBe(MAX_PARCELS);
    expect(s.gifts?.parcels.at(-1)?.id).toBe("p29");
    expect(isBaseState(s)).toBe(true);
  });
});
