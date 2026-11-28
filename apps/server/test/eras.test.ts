import { ERA_NOTICE_MS, ERA_TRANSITION_MS } from "@revolt/rules";
import { afterEach, beforeEach, expect, test } from "vitest";
import { serverOpenedAt } from "../src/db/servers.ts";
import { body, newGuest, startServer, T0, type Server } from "./harness.ts";
import { intent } from "./map-helpers.ts";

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
  });
  server.now = T0 + ERA_TRANSITION_MS - ERA_NOTICE_MS;
  expect(await era(g.token)).toMatchObject({ era: "liberation", noticeActive: true });
  server.now = T0 + ERA_TRANSITION_MS;
  expect(await era(g.token)).toMatchObject({ era: "modern", noticeActive: false });
});

test("a server with no recorded opening stays in the first era", async () => {
  const g = await newGuest(server);
  await server.env.DB.prepare("DELETE FROM servers").run();
  expect(await era(g.token)).toEqual({ era: "liberation", openedAt: null, noticeAt: null, transitionAt: null, noticeActive: false });
});

test("snipers and tanks train only once the server is modern; infantry train in both eras", async () => {
  server.now = T0;
  const g = await newGuest(server);
  const train = async (troop: string): Promise<Record<string, unknown>> =>
    body(await intent(server, g.token, { type: "train", troop, count: 1 }));
  expect(await train("sniper")).toMatchObject({ ok: false, reason: "era_locked" });
  expect(await train("tank")).toMatchObject({ ok: false, reason: "era_locked" });
  server.now = T0 + ERA_TRANSITION_MS - 1;
  expect(await train("tank")).toMatchObject({ ok: false, reason: "era_locked" });
  server.now = T0 + ERA_TRANSITION_MS;
  expect(await train("tank")).toMatchObject({ ok: true });
  // The barracks train one batch at a time, whatever the type.
  expect(await train("infantry")).toMatchObject({ ok: false, reason: "training_busy" });
});
