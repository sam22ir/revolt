import { ERA_FINAL_PUSH_MS, ERA_TRANSITION_MS, RAID_NEWBIE_SHIELD_MS } from "@revolt/rules";
import { afterEach, beforeEach, expect, test } from "vitest";
import { sendEraPushes } from "../src/push/era-push.ts";
import { intent } from "./map-helpers.ts";
import { body, DAY, startServer, T0, type Server, developedGuest } from "./harness.ts";

// The modern era is hidden until the colonial era is finished: without the MODERN_ERA var no server ever leaves the first era.
const ADMIN = "0123456789abcdef-admin";
let server: Server;
beforeEach(async () => {
  server = await startServer({ ADMIN_TOKEN: ADMIN });
  server.now = T0;
});
afterEach(() => server.dispose());

const JUMP = T0 + ERA_TRANSITION_MS;
const FIRST_ERA = { era: "liberation", openedAt: null, noticeAt: null, transitionAt: null, noticeActive: false, finalPushActive: false, shieldUntil: null, shieldActive: false };
const get = async (token: string, path: string): Promise<Record<string, any>> => body(await server.request("GET", path, { token })); // eslint-disable-line @typescript-eslint/no-explicit-any

test("the state never announces, counts down to or reaches the modern era", async () => {
  const g = await developedGuest(server);
  for (const now of [T0, JUMP - 3 * DAY, JUMP - 60_000, JUMP, JUMP + 60 * DAY]) {
    server.now = now;
    const s = await get(g.token, "/v1/state");
    expect(s.era).toEqual(FIRST_ERA);
    expect(s.raid).toBeNull();
    expect(s.state.eraJump).toBeUndefined();
  }
});

test("only a value of 1 opens it", async () => {
  const off = await startServer({ MODERN_ERA: "0" });
  try {
    off.now = T0;
    const g = await developedGuest(off);
    off.now = JUMP;
    expect((await body(await off.request("GET", "/v1/state", { token: g.token }))).era).toEqual(FIRST_ERA);
  } finally {
    await off.dispose();
  }
});

test("long after day 14: no modern troops or buildings, no final push, the Hall stays closed and nothing is pushed", async () => {
  const g = await developedGuest(server);
  await server.request("POST", "/v1/push/register", { token: g.token, body: { token: "tok", locale: "en" } });
  const sent: string[] = [];
  const sender = { send: async (_: readonly string[], m: { title: string }): Promise<string[]> => { sent.push(m.title); return []; } };

  server.now = JUMP - ERA_FINAL_PUSH_MS + 60_000;
  const before = await get(g.token, "/v1/missions");
  expect(JSON.stringify(before)).toContain("daily_build");
  expect(JSON.stringify(before)).not.toContain("push_");
  await sendEraPushes(server.env, server.now, sender);

  server.now = JUMP + 60_000;
  await sendEraPushes(server.env, server.now, sender);
  expect(sent).toEqual([]);
  for (const troop of ["sniper", "tank", "truck"]) expect(await body(await intent(server, g.token, { type: "train", troop, count: 1 }))).toMatchObject({ ok: false, reason: "not_in_era" });
  for (const building of ["well", "oil_depot"]) expect(await body(await intent(server, g.token, { type: "upgrade", building }))).toMatchObject({ ok: false, reason: "not_in_era" });
  expect(await get(g.token, "/v1/hall")).toMatchObject({ open: false });
  expect(JSON.stringify(await get(g.token, "/v1/missions"))).not.toContain("modern_");
});

test("a base that had already jumped goes back to the first era: infantry only and no raids", async () => {
  const g = await developedGuest(server);
  await server.env.DB.prepare("UPDATE bases SET state = json_set(state, '$.eraJump', json(?), '$.levels.hq', 3, '$.troops.sniper', 4, '$.troops.tank', 2) WHERE account_id = ?")
    .bind(JSON.stringify({ at: JUMP, veterans: 5, catchUp: false, victories: 0 }), g.res.account.id)
    .run();
  server.now = JUMP + RAID_NEWBIE_SHIELD_MS + 10 * DAY;
  const s = await get(g.token, "/v1/state");
  expect(s.era.era).toBe("liberation");
  expect(s.raid).toBeNull();
  expect(s.state.troops).toMatchObject({ sniper: 0, tank: 0 });
  expect(s.state.troops.infantry).toBeGreaterThanOrEqual(6);
  expect((await get(g.token, "/v1/reports")).reports).toEqual([]);
});

test("the admin's private preview server still shows the modern era", async () => {
  const made = await body(await server.request("POST", "/v1/admin/era-preview", { token: ADMIN, body: { jumpInMs: 0 } }));
  expect((await get(made.token as string, "/v1/state")).era).toMatchObject({ era: "modern" });
});
