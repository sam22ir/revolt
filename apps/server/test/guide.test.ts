import { createBaseState, createNewBaseState, GUIDE_COST, GUIDE_LOOT_IDS, GUIDE_RAID_REWARD, GUIDE_RECRUITS, NO_WORLD, startUpgrade } from "@revolt/rules";
import { afterEach, beforeEach, describe, expect, test } from "vitest";
import { body, newGuest, startServer, T0, HOUR, type Json, type Server } from "./harness.ts";
import { getState, intent } from "./map-helpers.ts";

let server: Server;
beforeEach(async () => {
  server = await startServer();
});
afterEach(() => server.dispose());

const say = async (token: string, b: unknown): Promise<Json> => body(await intent(server, token, b));
const get = async (token: string, path: string): Promise<Json> => body(await server.request("GET", path, { token }));
/** Lets the clock run past a build or training, so the next read completes it. */
const wait = (ms: number): void => {
  server.now += ms + 1_000;
};
const BUILD_MS: Record<string, number> = { hq: 5_000, farm: 10_000, armory: 10_000, barracks: 15_000, watchtower: 15_000 };

describe("guided opening intents", () => {
  test("a new account starts at the loot step, on a base of plots: level 0 everywhere, empty stores, no troops", async () => {
    const g = await newGuest(server);
    expect((await get(g.token, "/v1/state")).guide).toEqual({ stage: "loot", loot: [] });
    const s = await getState(server, g.token);
    expect(Object.values(s.levels).every((l) => l === 0)).toBe(true);
    expect(s.resources).toEqual({ food: 0, materiel: 0, funds: 0, support: 0, water: 0, fuel: 0 });
    expect(s.troops.infantry).toBe(0);
  });

  test("each pile pays once; the piles pay exactly the opening's cost; the last pile opens the HQ step", async () => {
    const g = await newGuest(server);
    const r1 = await say(g.token, { type: "guide_loot", item: "crates" });
    expect(r1.ok).toBe(true);
    expect(r1.state.resources.materiel).toBe(GUIDE_COST.materiel);
    expect(await say(g.token, { type: "guide_loot", item: "crates" })).toMatchObject({ ok: false, reason: "already_collected" });
    for (const item of GUIDE_LOOT_IDS.filter((i) => i !== "crates")) expect((await say(g.token, { type: "guide_loot", item })).ok).toBe(true);
    const s = await getState(server, g.token);
    expect(s.resources.food).toBe(GUIDE_COST.food);
    expect(s.resources.funds).toBe(GUIDE_COST.funds);
    expect(s.resources.water).toBe(0);
    expect((await get(g.token, "/v1/state")).guide.stage).toBe("hq");
  });

  test("an unknown pile or step is a bad request, and the client's numbers are ignored", async () => {
    const g = await newGuest(server);
    expect((await intent(server, g.token, { type: "guide_loot", item: "trees" })).status).toBe(400);
    expect((await intent(server, g.token, { type: "guide_next", step: "loot" })).status).toBe(400);
    expect((await intent(server, g.token, { type: "guide_loot", item: "water_can" })).status).toBe(400);
    const r = await say(g.token, { type: "guide_loot", item: "crates", materiel: 1e9, resources: { food: 1e9 } });
    expect(r.ok).toBe(true);
    expect(r.state.resources.food).toBe(0);
    expect(r.state.resources.materiel).toBe(GUIDE_COST.materiel);
  });

  test("a step is refused until the base meets it, and a step out of turn does nothing", async () => {
    const g = await newGuest(server);
    for (const item of GUIDE_LOOT_IDS) await say(g.token, { type: "guide_loot", item });
    expect(await say(g.token, { type: "guide_next", step: "supplies" })).toMatchObject({ ok: false, reason: "not_current" });
    expect(await say(g.token, { type: "guide_next", step: "hq" })).toMatchObject({ ok: false, reason: "requirement_unmet" });
    expect((await get(g.token, "/v1/state")).guide.stage).toBe("hq");
  });

  test("the whole opening through the real queue and training, ending in a held raid", async () => {
    const g = await newGuest(server);
    for (const item of GUIDE_LOOT_IDS) await say(g.token, { type: "guide_loot", item });
    const build = async (building: string) => {
      const r = await say(g.token, { type: "upgrade", building });
      expect(r.ok, `${building}: ${r.reason ?? ""}`).toBe(true);
      wait(BUILD_MS[building]!);
    };
    await build("hq");
    expect((await say(g.token, { type: "guide_next", step: "hq" })).ok).toBe(true);
    await build("farm");
    await build("armory");
    expect((await say(g.token, { type: "guide_next", step: "supplies" })).ok).toBe(true);
    await build("barracks");
    expect((await say(g.token, { type: "guide_next", step: "barracks" })).ok).toBe(true);
    expect((await say(g.token, { type: "train", troop: "infantry", count: GUIDE_RECRUITS })).ok).toBe(true);
    wait(60_000);
    expect((await say(g.token, { type: "guide_next", step: "train" })).ok).toBe(true);
    await build("watchtower");
    expect((await say(g.token, { type: "guide_next", step: "wall" })).ok).toBe(true);
    const raid = await say(g.token, { type: "guide_next", step: "raid" });
    expect(raid.ok).toBe(true);
    expect(raid.raid.held).toBe(true);
    expect(raid.raid.battle.rounds.length).toBeGreaterThan(0);
    expect(raid.guide).toEqual({ stage: "done", loot: [...GUIDE_LOOT_IDS] });
    expect(await say(g.token, { type: "guide_next", step: "raid" })).toMatchObject({ ok: false, reason: "guide_done" });
  });

  test("a lost first raid still pays the reward, and the opening ends with no retry", async () => {
    const g = await newGuest(server);
    // A base with a watchtower and no soldiers: the raid is lost, the step is reached without the recruits.
    const base = createNewBaseState(server.now);
    const withWatchtower = { ...base, levels: { ...base.levels, watchtower: 1 } };
    await server.env.DB.prepare("UPDATE bases SET state = ?, guide = ? WHERE account_id = ?")
      .bind(JSON.stringify(withWatchtower), JSON.stringify({ stage: "raid", loot: [...GUIDE_LOOT_IDS] }), g.res.account.id).run();
    const raid = await say(g.token, { type: "guide_next", step: "raid" });
    expect(raid.ok).toBe(true);
    expect(raid.raid.held).toBe(false);
    expect(raid.guide).toEqual({ stage: "done", loot: [...GUIDE_LOOT_IDS] });
    expect(raid.state.resources.food).toBeGreaterThanOrEqual(GUIDE_RAID_REWARD.resources?.food ?? 0);
    expect(raid.state.resources.materiel).toBeGreaterThanOrEqual(GUIDE_RAID_REWARD.resources?.materiel ?? 0);
    expect(await say(g.token, { type: "guide_next", step: "raid" })).toMatchObject({ ok: false, reason: "guide_done" });
  });

  test("skip ends the opening and pays the piles not yet collected, once", async () => {
    const g = await newGuest(server);
    await say(g.token, { type: "guide_loot", item: "sacks" });
    const r = await say(g.token, { type: "guide_skip" });
    expect(r.ok).toBe(true);
    expect(r.guide.stage).toBe("done");
    expect([...r.guide.loot].sort()).toEqual([...GUIDE_LOOT_IDS].sort());
    expect(r.state.resources.materiel).toBe(GUIDE_COST.materiel);
    expect(r.state.resources.funds).toBe(GUIDE_COST.funds);
    expect(r.state.resources.water).toBe(0);
    expect(await say(g.token, { type: "guide_skip" })).toMatchObject({ ok: false, reason: "guide_done" });
  });

  test("the well is refused in the liberation era, the opening or not", async () => {
    const g = await newGuest(server);
    expect(await say(g.token, { type: "upgrade", building: "well" })).toMatchObject({ ok: false, reason: "not_in_era" });
    expect(await say(g.token, { type: "guide_skip" })).toMatchObject({ ok: true });
    expect(await say(g.token, { type: "upgrade", building: "well" })).toMatchObject({ ok: false, reason: "not_in_era" });
  });

  test("the quest chain waits for the opening, then starts", async () => {
    const g = await newGuest(server);
    expect((await get(g.token, "/v1/missions")).quest).toBeNull();
    expect(await say(g.token, { type: "guide_skip" })).toMatchObject({ ok: true });
    expect((await get(g.token, "/v1/missions")).quest?.id).toBe("first_farm");
  });
});

describe("an imported save", () => {
  test("starts with the opening already finished, so nothing is replayed", async () => {
    const r = startUpgrade(createBaseState(T0 - HOUR), "hq", T0 - HOUR, NO_WORLD);
    if (!r.ok) throw new Error(r.reason);
    const g = await newGuest(server, r.state);
    expect(g.res.imported).toBe(true);
    expect(g.res.guide).toEqual({ stage: "done", loot: [] });
    expect((await get(g.token, "/v1/state")).guide).toEqual({ stage: "done", loot: [] });
  });
});

