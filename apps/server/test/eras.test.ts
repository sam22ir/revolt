import { CATCH_UP_PACK, CATCH_UP_WINDOW_MS, ERA_JUMP_PACK, ERA_NOTICE_MS, ERA_SHIELD_MS, ERA_TRANSITION_MS, NEW_SERVER_EVERY_MS } from "@revolt/rules";
import { afterEach, beforeEach, expect, test } from "vitest";
import { serverOpenedAt } from "../src/db/servers.ts";
import { intent } from "./map-helpers.ts";
import { body, newGuest, startServer, T0, type Server } from "./harness.ts";

let server: Server;
beforeEach(async () => {
  server = await startServer();
});
afterEach(() => server.dispose());

const era = async (token: string): Promise<Record<string, unknown>> =>
  (await body(await server.request("GET", "/v1/state", { token }))).era as Record<string, unknown>;

test("the first account on a server records when it opened; later ones do not move it", async () => {
  expect(await serverOpenedAt(server.env.DB, "algeria-1")).toBeNull();
  server.now = T0;
  await newGuest(server);
  server.now = T0 + 5 * 60_000;
  await newGuest(server);
  expect(await serverOpenedAt(server.env.DB, "algeria-1")).toBe(T0);
  expect(await serverOpenedAt(server.env.DB, "vietnam-1")).toBeNull();
});

test("the state carries the server's era timeline at the server's own time", async () => {
  server.now = T0;
  const g = await newGuest(server);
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
  const g = await newGuest(server);
  await server.env.DB.prepare("DELETE FROM servers").run();
  expect(await era(g.token)).toEqual({ era: "liberation", openedAt: null, noticeAt: null, transitionAt: null, noticeActive: false, finalPushActive: false, shieldUntil: null, shieldActive: false });
});

test("snipers and tanks can only be trained once the server is in the modern era", async () => {
  server.now = T0;
  const g = await newGuest(server);
  const train = async (troop: string) => body(await intent(server, g.token, { type: "train", troop, count: 1 }));
  expect(await train("sniper")).toMatchObject({ ok: false, reason: "not_in_era" });
  expect(await train("tank")).toMatchObject({ ok: false, reason: "not_in_era" });
  server.now = T0 + ERA_TRANSITION_MS;
  expect(await train("sniper")).not.toMatchObject({ reason: "not_in_era" });
});

test("the well and the oil depot can only be upgraded once the server is in the modern era", async () => {
  server.now = T0;
  const g = await newGuest(server);
  const upgrade = async (building: string) => body(await intent(server, g.token, { type: "upgrade", building }));
  expect(await upgrade("well")).toMatchObject({ ok: false, reason: "not_in_era" });
  expect(await upgrade("oil_depot")).toMatchObject({ ok: false, reason: "not_in_era" });
  server.now = T0 + ERA_TRANSITION_MS;
  expect(await upgrade("well")).not.toMatchObject({ reason: "not_in_era" });
});

test("a new server opens 4 days before the newest jumps, and its accounts have their own liberation era", async () => {
  server.now = T0;
  const first = await newGuest(server);
  server.now = T0 + NEW_SERVER_EVERY_MS - 1;
  await newGuest(server);
  expect(await serverOpenedAt(server.env.DB, "algeria-2")).toBeNull();
  server.now = T0 + NEW_SERVER_EVERY_MS;
  const second = await newGuest(server);
  expect(await serverOpenedAt(server.env.DB, "algeria-2")).toBe(T0 + NEW_SERVER_EVERY_MS);
  server.now = T0 + ERA_TRANSITION_MS;
  expect(await era(first.token)).toMatchObject({ era: "modern" });
  expect(await era(second.token)).toMatchObject({ era: "liberation", openedAt: T0 + NEW_SERVER_EVERY_MS });
});

test("the jump to the modern era is applied once: veterans, the starter pack, and the catch-up bundle for a late joiner", async () => {
  server.now = T0;
  const early = await newGuest(server);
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
  const g = await newGuest(server);
  server.now = T0 + ERA_TRANSITION_MS - 1000;
  const s = (await body(await server.request("GET", "/v1/state", { token: g.token }))).state as { eraJump?: unknown };
  expect(s.eraJump).toBeUndefined();
});
