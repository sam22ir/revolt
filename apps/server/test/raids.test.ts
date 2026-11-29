import { ERA_TRANSITION_MS, RAID_NEWBIE_SHIELD_MS, RAID_WINDOW_MS, type BattleReport } from "@revolt/rules";
import { afterEach, beforeEach, expect, test } from "vitest";
import { body, newGuest, startServer, T0, type Server } from "./harness.ts";

let server: Server;
beforeEach(async () => {
  server = await startServer();
});
afterEach(() => server.dispose());

const state = async (token: string): Promise<Record<string, any>> => body(await server.request("GET", "/v1/state", { token })); // eslint-disable-line @typescript-eslint/no-explicit-any
const reports = async (token: string): Promise<BattleReport[]> => (await body(await server.request("GET", "/v1/reports", { token }))).reports as BattleReport[];

const JUMP = T0 + ERA_TRANSITION_MS;

test("no raids in the first era, and none during the newbie shield after the jump", async () => {
  server.now = T0;
  const g = await newGuest(server);
  server.now = JUMP - 1;
  expect((await state(g.token)).raid).toBeNull();
  server.now = JUMP + RAID_NEWBIE_SHIELD_MS - 1;
  await state(g.token);
  expect(await reports(g.token)).toEqual([]);
});

test("after the shield the Legion raids: one report per raid, written once, and a warning before the next", async () => {
  server.now = T0;
  const g = await newGuest(server);
  server.now = JUMP;
  await state(g.token);
  // Lift the HQ so the base is raidable; the starter base is level 1.
  const row = await server.env.DB.prepare("SELECT state FROM bases").first<{ state: string }>();
  const s = JSON.parse(row!.state);
  s.levels.hq = 3;
  await server.env.DB.prepare("UPDATE bases SET state = ?").bind(JSON.stringify(s)).run();
  server.now = JUMP + RAID_NEWBIE_SHIELD_MS + 6 * RAID_WINDOW_MS;
  const first = await state(g.token);
  const list = await reports(g.token);
  expect(list.length).toBeGreaterThan(0);
  expect(list.every((r) => r.raid !== undefined && r.id.startsWith("raid:"))).toBe(true);
  expect(first.state.raid.settledWindow).toBeGreaterThan(0);
  // Reading again changes nothing.
  await state(g.token);
  expect((await reports(g.token)).length).toBe(list.length);
  // The warning appears 30 minutes before some later raid.
  let warned = false;
  for (let t = server.now; t < server.now + 3 * RAID_WINDOW_MS && !warned; t += 5 * 60_000) {
    server.now = t;
    const r = (await state(g.token)).raid;
    if (r !== null) {
      warned = true;
      expect(r.arriveAt).toBeGreaterThan(t);
      expect(r.arriveAt - r.warnAt).toBe(30 * 60_000);
    }
  }
  expect(warned).toBe(true);
});
