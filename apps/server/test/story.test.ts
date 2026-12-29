import { chaptersFor } from "@revolt/rules";
import { afterEach, beforeEach, describe, expect, test } from "vitest";
import { body, startServer, type Json, type Server, developedGuest } from "./harness.ts";
import { editBase, getMap, getState, heroIntent, intent, march, nearestNpc } from "./map-helpers.ts";

let server: Server;
beforeEach(async () => {
  server = await startServer();
});
afterEach(() => server.dispose());

const say = async (token: string, b: unknown): Promise<Json> => body(await intent(server, token, b));

describe("story_claim", () => {
  test("refused until the objectives are met, then pays the reward once and moves on", async () => {
    const g = await developedGuest(server);
    expect(await say(g.token, { type: "story_claim" })).toMatchObject({ ok: false, reason: "objectives_unmet" });
    expect((await say(g.token, { type: "upgrade", building: "hq" })).ok).toBe(true);
    server.now += 59_000;
    expect(await say(g.token, { type: "story_claim" })).toMatchObject({ ok: false, reason: "objectives_unmet" });
    server.now += 1000;
    const r = await say(g.token, { type: "story_claim" });
    expect(r.ok).toBe(true);
    expect(r.state.story.chapter).toBe(1);
    expect(r.state.resources.funds).toBeGreaterThan(0);
    expect(await getState(server, g.token)).toEqual(r.state);
    // The same chapter cannot be claimed twice: the next one is now current and unmet.
    expect(await say(g.token, { type: "story_claim" })).toMatchObject({ ok: false, reason: "objectives_unmet" });
  });

  test("numbers and chapters sent by the client are ignored", async () => {
    const g = await developedGuest(server);
    const r = await say(g.token, { type: "story_claim", chapter: 3, reward: { support: 1e9 }, victories: 99 });
    expect(r).toMatchObject({ ok: false, reason: "objectives_unmet" });
    expect(r.state.story).toEqual({ chapter: 0, victories: 0 });
  });

  test("the whole placeholder campaign can be played through the public intents", async () => {
    const g = await developedGuest(server);
    const t = g.token;
    // Chapter 1: upgrade the headquarters.
    await say(t, { type: "upgrade", building: "hq" });
    server.now += 60_000;
    expect((await say(t, { type: "story_claim" })).ok).toBe(true);
    // Chapter 2: recruit the first hero (the hall must be built up first) and have 20 troops.
    await editBase(server, g.res.account.id, (s) => {
      s.levels.hero_hall = 2;
    });
    const drawn = await heroIntent(server, t, "recruit");
    expect(drawn.ok).toBe(true);
    const hero = drawn.draw.heroId as string;
    const train = await say(t, { type: "train", troop: "infantry", count: 10 });
    expect(train.ok).toBe(true);
    server.now = train.state.training.endsAt;
    expect((await say(t, { type: "story_claim" })).ok).toBe(true);
    // Chapter 3: level the hero (shards are arranged directly), win a march with it, come home.
    await editBase(server, g.res.account.id, (s) => {
      s.heroes.owned[hero].shards = 50;
      s.resources.food = s.resources.materiel = s.resources.funds = 10_000;
    });
    expect((await heroIntent(server, t, "hero_level", hero)).ok).toBe(true);
    expect(await say(t, { type: "story_claim" })).toMatchObject({ ok: false, reason: "objectives_unmet" });
    const npc = nearestNpc(await getMap(server, t));
    const sent = await march(server, t, npc.id, { infantry: 20 }, { lead: hero, deputies: [] });
    expect(sent.ok).toBe(true);
    const m = sent.state.marches[0];
    server.now = m.arriveAt;
    await server.fireAlarm();
    server.now = m.returnAt;
    await server.fireAlarm();
    const home = await getState(server, t);
    expect(home.story.victories).toBe(1);
    const last = await say(t, { type: "story_claim" });
    expect(last.ok).toBe(true);
    expect(last.state.story.chapter).toBe(3);
    // The rest of the way to 1962: each chapter waits for its goals, then is claimed. The goals themselves are arranged.
    const total = chaptersFor().filter((c) => c.era === undefined).length;
    expect(total).toBe(10);
    expect(await say(t, { type: "story_claim" })).toMatchObject({ ok: false, reason: "objectives_unmet" });
    await editBase(server, g.res.account.id, (s) => {
      Object.assign(s.levels, { hq: 6, watchtower: 4 });
      s.troops.infantry = 200;
      s.story.victories = 40;
      s.heroes.owned = { mountain_guide: { level: 3, shards: 0 }, dock_foreman: { level: 1, shards: 0 } };
      s.villages = Object.fromEntries(["a", "b", "c", "d", "e"].map((v) => [v, { trust: 1, at: server.now, taught: 0, helpedDay: 1 }]));
      s.lessons = ["hidden_paths", "repair_work"];
      s.sweep = { settledWindow: 1e6, calmUntil: 0, order: null, survived: 3, beaten: 0 };
    });
    for (let i = 3; i < total; i++) expect((await say(t, { type: "story_claim" })).state.story.chapter).toBe(i + 1);
    expect(await say(t, { type: "story_claim" })).toMatchObject({ ok: false, reason: "story_complete" });
  });

  test("a stale base without story progress still claims from chapter 1", async () => {
    const g = await developedGuest(server);
    await editBase(server, g.res.account.id, (s) => {
      delete s.story;
      s.levels.hq = 2;
    });
    const r = await say(g.token, { type: "story_claim" });
    expect(r.ok).toBe(true);
    expect(r.state.story.chapter).toBe(1);
  });
});
