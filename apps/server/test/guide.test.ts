import { createBaseState, GUIDE_LOOT_IDS, NO_WORLD, startUpgrade } from "@revolt/rules";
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
const STEPS = ["hq", "housing", "supplies", "wall", "garrison", "raid"] as const;

describe("guided opening intents", () => {
  test("a new account starts at the loot step, and the state shows it", async () => {
    const g = await newGuest(server);
    expect((await get(g.token, "/v1/state")).guide).toEqual({ stage: "loot", loot: [] });
  });

  test("loot pays once per pile and the last pile opens the HQ step", async () => {
    const g = await newGuest(server);
    const before = (await getState(server, g.token)).resources.materiel;
    const r = await say(g.token, { type: "guide_loot", item: "trees" });
    expect(r.ok).toBe(true);
    expect(r.state.resources.materiel).toBeGreaterThan(before);
    expect(await say(g.token, { type: "guide_loot", item: "trees" })).toMatchObject({ ok: false, reason: "already_collected" });
    for (const item of GUIDE_LOOT_IDS.filter((i) => i !== "trees")) expect((await say(g.token, { type: "guide_loot", item })).ok).toBe(true);
    expect((await get(g.token, "/v1/state")).guide.stage).toBe("hq");
  });

  test("an unknown pile or step is a bad request, and the client's numbers are ignored", async () => {
    const g = await newGuest(server);
    expect((await intent(server, g.token, { type: "guide_loot", item: "gold" })).status).toBe(400);
    expect((await intent(server, g.token, { type: "guide_next", step: "loot" })).status).toBe(400);
    const r = await say(g.token, { type: "guide_loot", item: "water_can", water: 1e9, resources: { food: 1e9 } });
    expect(r.ok).toBe(true);
    expect(r.state.resources.food).toBeLessThan(1e6);
  });

  test("the steps run in order and a step out of turn does nothing", async () => {
    const g = await newGuest(server);
    for (const item of GUIDE_LOOT_IDS) await say(g.token, { type: "guide_loot", item });
    expect(await say(g.token, { type: "guide_next", step: "supplies" })).toMatchObject({ ok: false, reason: "not_current" });
    for (const step of STEPS) {
      const r = await say(g.token, { type: "guide_next", step });
      expect(r.ok).toBe(true);
    }
    expect((await get(g.token, "/v1/state")).guide).toEqual({ stage: "done", loot: [...GUIDE_LOOT_IDS] });
  });

  test("supplies and garrison build at once, and the raid pays once", async () => {
    const g = await newGuest(server);
    for (const item of GUIDE_LOOT_IDS) await say(g.token, { type: "guide_loot", item });
    await say(g.token, { type: "guide_next", step: "hq" });
    await say(g.token, { type: "guide_next", step: "housing" });
    const supplies = await say(g.token, { type: "guide_next", step: "supplies" });
    expect(supplies.state.levels.farm).toBe(2);
    expect(supplies.state.levels.armory).toBe(2);
    expect(supplies.state.queue).toBeNull();
    await say(g.token, { type: "guide_next", step: "wall" });
    const garrison = await say(g.token, { type: "guide_next", step: "garrison" });
    expect(garrison.state.levels.barracks).toBe(2);
    expect(garrison.state.troops.infantry).toBe(supplies.state.troops.infantry + 10);
    await say(g.token, { type: "guide_next", step: "raid" });
    const again = await say(g.token, { type: "guide_next", step: "raid" });
    expect(again).toMatchObject({ ok: false, reason: "guide_done" });
  });

  test("skip ends the opening with no grants, once", async () => {
    const g = await newGuest(server);
    const before = await getState(server, g.token);
    const r = await say(g.token, { type: "guide_skip" });
    expect(r.ok).toBe(true);
    expect(r.guide).toEqual({ stage: "done", loot: [] });
    expect(r.state.levels).toEqual(before.levels);
    expect(await say(g.token, { type: "guide_skip" })).toMatchObject({ ok: false, reason: "guide_done" });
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
