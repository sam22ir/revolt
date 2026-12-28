import { CATCH_UP_PACK, CATCH_UP_WINDOW_MS, ERA_JUMP_PACK, ERA_NOTICE_MS, ERA_SHIELD_MS, ERA_TRANSITION_MS, NEW_SERVER_EVERY_MS } from "@revolt/rules";
import { afterEach, beforeEach, expect, test } from "vitest";
import { serverOpenedAt } from "../src/db/servers.ts";
import { intent } from "./map-helpers.ts";
import { body, startServer, T0, type Server, developedGuest } from "./harness.ts";

let server: Server;
beforeEach(async () => {
  server = await startServer({ MODERN_ERA: "1" });
});
afterEach(() => server.dispose());

const era = async (token: string): Promise<Record<string, unknown>> =>
  (await body(await server.request("GET", "/v1/state", { token }))).era as Record<string, unknown>;

test("the first account on a server records when it opened; later ones do not move it", async () => {
  expect(await serverOpenedAt(server.env.DB, "algeria-1")).toBeNull();
  server.now = T0;
  await developedGuest(server);
  server.now = T0 + 5 * 60_000;
  await developedGuest(server);
  expect(await serverOpenedAt(server.env.DB, "algeria-1")).toBe(T0);
  expect(await serverOpenedAt(server.env.DB, "vietnam-1")).toBeNull();
});

test("the state carries the server's era timeline at the server's own time", async () => {
  server.now = T0;
  const g = await developedGuest(server);
  expect(await era(g.token)).toEqual({
    era: "liberation",
    openedAt: T0,
    noticeAt: T0 + ERA_TRANSITION_MS - ERA_NOTICE_MS,
    transitionAt: T0 + ERA_TRANSITION_MS,
    noticeActive: false,
    finalPushActive: false,
    shieldUntil: T0 + ERA_TRANSITION_MS + ERA_SHIELD_MS,
    shieldActive: false,
  });
  server.now = T0 + ERA_TRANSITION_MS - ERA_NOTICE_MS;
  expect(await era(g.token)).toMatchObject({ era: "liberation", noticeActive: true });
  server.now = T0 + ERA_TRANSITION_MS;
  expect(await era(g.token)).toMatchObject({ era: "modern", noticeActive: false });
});

test("a server with no recorded opening stays in the first era", async () => {
  const g = await developedGuest(server);
  await server.env.DB.prepare("DELETE FROM servers").run();
  expect(await era(g.token)).toEqual({ era: "liberation", openedAt: null, noticeAt: null, transitionAt: null, noticeActive: false, finalPushActive: false, shieldUntil: null, shieldActive: false });
});

test("snipers and tanks can only be trained once the server is in the modern era", async () => {
  server.now = T0;
  const g = await developedGuest(server);
  const train = async (troop: string) => body(await intent(server, g.token, { type: "train", troop, count: 1 }));
  expect(await train("sniper")).toMatchObject({ ok: false, reason: "not_in_era" });
  expect(await train("tank")).toMatchObject({ ok: false, reason: "not_in_era" });
  server.now = T0 + ERA_TRANSITION_MS;
  expect(await train("sniper")).not.toMatchObject({ reason: "not_in_era" });
});

test("the well and the oil depot can only be upgraded once the server is in the modern era", async () => {
  server.now = T0;
  const g = await developedGuest(server);
  const upgrade = async (building: string) => body(await intent(server, g.token, { type: "upgrade", building }));
  expect(await upgrade("well")).toMatchObject({ ok: false, reason: "not_in_era" });
  expect(await upgrade("oil_depot")).toMatchObject({ ok: false, reason: "not_in_era" });
  server.now = T0 + ERA_TRANSITION_MS;
  expect(await upgrade("well")).not.toMatchObject({ reason: "not_in_era" });
});

test("a new server opens 4 days before the newest jumps, and its accounts have their own liberation era", async () => {
  server.now = T0;
  const first = await developedGuest(server);
  server.now = T0 + NEW_SERVER_EVERY_MS - 1;
  await developedGuest(server);
  expect(await serverOpenedAt(server.env.DB, "algeria-2")).toBeNull();
  server.now = T0 + NEW_SERVER_EVERY_MS;
  const second = await developedGuest(server);
  expect(await serverOpenedAt(server.env.DB, "algeria-2")).toBe(T0 + NEW_SERVER_EVERY_MS);
  server.now = T0 + ERA_TRANSITION_MS;
  expect(await era(first.token)).toMatchObject({ era: "modern" });
  expect(await era(second.token)).toMatchObject({ era: "liberation", openedAt: T0 + NEW_SERVER_EVERY_MS });
});

test("the jump to the modern era is applied once: veterans, the starter pack, and the catch-up bundle for a late joiner", async () => {
  server.now = T0;
  const early = await developedGuest(server);
  server.now = T0 + ERA_TRANSITION_MS - CATCH_UP_WINDOW_MS + 1000;
  // A player who joined on the old server after the cut-off is placed on the next one, so move the opening instead to make one late.
  const accountId = ((early.res.account as { id: string }).id);
  await server.env.DB.prepare("UPDATE accounts SET created_at = ? WHERE id = ?").bind(server.now, accountId).run();
  server.now = T0 + ERA_TRANSITION_MS;
  const first = (await body(await server.request("GET", "/v1/state", { token: early.token }))).state as { eraJump: { veterans: number; catchUp: boolean }; resources: { water: number; fuel: number } };
  expect(first.eraJump).toMatchObject({ veterans: 10, catchUp: true });
  expect(first.resources.water).toBeGreaterThanOrEqual(ERA_JUMP_PACK.water + CATCH_UP_PACK.water);
  server.now += 1000;
  const again = (await body(await server.request("GET", "/v1/state", { token: early.token }))).state as { eraJump: { at: number }; resources: { water: number } };
  expect(again.eraJump.at).toBe(T0 + ERA_TRANSITION_MS);
  expect(again.resources.water).toBeLessThan(first.resources.water + 50);
});

test("a base that has not reached the jump has no era record", async () => {
  server.now = T0;
  const g = await developedGuest(server);
  server.now = T0 + ERA_TRANSITION_MS - 1000;
  const s = (await body(await server.request("GET", "/v1/state", { token: g.token }))).state as { eraJump?: unknown };
  expect(s.eraJump).toBeUndefined();
});

test("modern missions and chapters stay hidden until the jump, then follow the beginner chain", async () => {
  server.now = T0;
  const g = await developedGuest(server);
  // The beginner quests start after the guided opening, which this test skips.
  await server.request("POST", "/v1/intent", { token: g.token, body: { type: "guide_skip" } });
  const missions = async () => body(await server.request("GET", "/v1/missions", { token: g.token }));
  // First era: the beginner chain only (11 steps) and no modern chapter can be claimed.
  expect((await missions()).quest).toMatchObject({ id: "first_farm", steps: 11 });
  // Every beginner quest claimed: nothing is left in the first era, but the modern chain opens at the jump.
  for (const id of ["first_farm", "first_armory", "first_treasury", "first_troops", "first_barracks", "first_hall", "first_hero", "first_victory", "first_chapter", "first_alliance", "first_hq"]) {
    await server.env.DB.prepare("INSERT INTO claims (account_id, key, granted, at) VALUES (?, ?, 1, ?)").bind((g.res.account as { id: string }).id, `quest:${id}`, T0).run();
  }
  expect((await missions()).quest).toBeNull();
  server.now = T0 + ERA_TRANSITION_MS;
  expect((await missions()).quest).toMatchObject({ id: "modern_well", step: 12, steps: 19, done: false });
  expect(await (await server.request("POST", "/v1/quests/claim", { token: g.token, body: { quest: "modern_well" } })).json()).toMatchObject({ ok: false, reason: "not_done" });
});
