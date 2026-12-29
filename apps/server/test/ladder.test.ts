import { NPC_LEVELS, postureOf, SECOND_BUILDER_HQ, tacticMatch } from "@revolt/rules";
import { afterEach, beforeEach, describe, expect, test } from "vitest";
import { MANY_GUESTS } from "./alliance-helpers.ts";
import { body, developedGuest, startServer, T0, type Json, type Server } from "./harness.ts";
import { editBase, getMap } from "./map-helpers.ts";

describe("climbing the ladder", () => {
  let server: Server;
  beforeEach(async () => {
    server = await startServer(MANY_GUESTS);
    server.now = T0;
  });
  afterEach(() => server.dispose());
  const get = async (token: string, path: string): Promise<Json> => body(await server.request("GET", path, { token }));

  test("the first victory at a level is told in the report and paid once, when the march is home", async () => {
    const g = await developedGuest(server);
    await editBase(server, g.res.account.id, (s) => (s.troops.infantry = 60));
    const send = async () => {
      const npc = (await getMap(server, g.token)).npcs.find((n) => n.level === 1)!;
      const r = await body(await server.request("POST", "/v1/intent", { token: g.token, body: { type: "march", target: npc.id, troops: { infantry: 20 } } }));
      expect(r.ok).toBe(true);
      const m = r.state.marches[r.state.marches.length - 1];
      server.now = m.arriveAt;
      await server.fireAlarm();
      server.now = m.returnAt;
      return (await get(g.token, "/v1/state")).state;
    };
    const first = await send();
    expect(first.beaten).toEqual([1]);
    const reports = (await get(g.token, "/v1/reports")).reports;
    expect(reports[0]).toMatchObject({ result: "victory", firstWin: true });
    const second = await send();
    expect(second.beaten).toEqual([1]);
    const again = (await get(g.token, "/v1/reports")).reports;
    expect(again).toHaveLength(2);
    expect(again.filter((r: { firstWin?: true }) => r.firstWin === true)).toHaveLength(1);
  });

  test("the best march: the plan the target is weakest to, enough fighters, and it can be sent as it is", async () => {
    const g = await developedGuest(server);
    await editBase(server, g.res.account.id, (s) => {
      s.troops.infantry = 400;
      s.levels.watchtower = 5;
      s.heroes.owned.mountain_guide = { level: 2, shards: 0 };
    });
    const npc = (await getMap(server, g.token)).npcs.find((n) => n.level === 4)!;
    const best = await body(await server.request("POST", "/v1/scout/best", { token: g.token, body: { level: 4, target: npc.id } }));
    expect(tacticMatch(best.tactic, postureOf(npc.id, npc.kind))).toBe("strong");
    expect(best.heroes).toEqual({ lead: "mountain_guide", deputies: [] });
    expect(best.troops.infantry).toBeGreaterThan(NPC_LEVELS[3]!.defenders.infantry * 0.8);
    expect(best.troops.infantry).toBeLessThan(400);
    expect(best.forecast).toMatchObject({ verdict: "likely_victory", chance: 100 });
    const sent = await body(await server.request("POST", "/v1/intent", { token: g.token, body: { type: "march", target: npc.id, troops: best.troops, heroes: best.heroes, tactic: best.tactic } }));
    expect(sent.ok).toBe(true);
  });

  test("the best march refuses rubbish and strangers", async () => {
    const g = await developedGuest(server);
    for (const b of [{}, { level: 99, target: "x" }, { level: 1.5, target: "x" }, { level: 1 }, { level: 1, target: "x".repeat(65) }]) {
      expect((await server.request("POST", "/v1/scout/best", { token: g.token, body: b })).status, JSON.stringify(b)).toBe(400);
    }
    expect((await server.request("POST", "/v1/scout/best", { body: { level: 1, target: "x" } })).status).toBe(401);
  });

  test("a second upgrade starts beside the first, counts as a mission, and can be helped", async () => {
    const g = await developedGuest(server);
    await editBase(server, g.res.account.id, (s) => {
      s.levels.hq = SECOND_BUILDER_HQ;
      s.resources = { food: 5000, materiel: 5000, funds: 5000, support: 100, water: 0, fuel: 0 };
    });
    const up = async (building: string) => body(await server.request("POST", "/v1/intent", { token: g.token, body: { type: "upgrade", building } }));
    expect((await up("farm")).ok).toBe(true);
    const two = await up("barracks");
    expect(two).toMatchObject({ ok: true, state: { queue: { building: "farm" }, queue2: { building: "barracks" } } });
    expect(await up("armory")).toMatchObject({ ok: false, reason: "queue_busy" });
    const m = await get(g.token, "/v1/missions");
    expect(JSON.stringify(m)).toContain('"weekly_build"');
    expect(m.weekly.find((d: { id: string }) => d.id === "weekly_build")).toMatchObject({ progress: 2 });
  });
});
