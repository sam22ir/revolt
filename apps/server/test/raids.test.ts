import { ERA_TRANSITION_MS, RAID_LOSS_SHIELD_MS, RAID_NEWBIE_SHIELD_MS, RAID_WINDOW_MS, raidPlanFor, stringSeed, type BattleReport } from "@revolt/rules";
import { afterEach, beforeEach, expect, test } from "vitest";
import { body, startServer, T0, type Server, developedGuest } from "./harness.ts";

let server: Server;
beforeEach(async () => {
  server = await startServer({ MODERN_ERA: "1" });
});
afterEach(() => server.dispose());

const state = async (token: string): Promise<Record<string, any>> => body(await server.request("GET", "/v1/state", { token })); // eslint-disable-line @typescript-eslint/no-explicit-any
const reports = async (token: string): Promise<BattleReport[]> => (await body(await server.request("GET", "/v1/reports", { token }))).reports as BattleReport[];

const JUMP = T0 + ERA_TRANSITION_MS;

test("no raids in the first era, and none during the newbie shield after the jump", async () => {
  server.now = T0;
  const g = await developedGuest(server);
  server.now = JUMP - 1;
  expect((await state(g.token)).raid).toBeNull();
  server.now = JUMP + RAID_NEWBIE_SHIELD_MS - 1;
  await state(g.token);
  expect(await reports(g.token)).toEqual([]);
});

test("after the shield the Legion raids: one report per raid, written once, and a warning before the next", async () => {
  server.now = T0;
  const g = await developedGuest(server);
  server.now = JUMP;
  await state(g.token);
  // Lift the HQ so the base is raidable; the starter base is level 1.
  await server.env.DB.prepare("UPDATE bases SET state = json_set(state, '$.levels.hq', 3) WHERE account_id = ?").bind(g.res.account.id).run();
  // Raids are drawn from the account id, so the windows are found from the same plan the server uses, not guessed: the first
  // raid after the shield, then the next one (its warning is read 30 minutes before it arrives).
  const seed = stringSeed(g.res.account.id);
  const planAt = (w: number) => raidPlanFor(seed, w, 1);
  let w = Math.ceil((JUMP + RAID_NEWBIE_SHIELD_MS) / RAID_WINDOW_MS);
  while (planAt(w) === null || planAt(w)!.arriveAt < JUMP + RAID_NEWBIE_SHIELD_MS) w++;
  const first_ = planAt(w)!;
  // A lost raid is followed by a few quiet hours: the next one to be warned of comes after them.
  let w2 = w + 1;
  while (planAt(w2) === null || planAt(w2)!.arriveAt < first_.arriveAt + RAID_LOSS_SHIELD_MS) w2++;
  const next = planAt(w2)!;

  server.now = first_.arriveAt + 1;
  const first = await state(g.token);
  const list = await reports(g.token);
  expect(list.length).toBeGreaterThan(0);
  expect(list.every((r) => r.raid !== undefined && r.id.startsWith("raid:"))).toBe(true);
  expect(first.state.raid.settledWindow).toBeGreaterThan(0);
  // Reading again changes nothing.
  await state(g.token);
  expect((await reports(g.token)).length).toBe(list.length);
  // The warning shows for the next raid from 30 minutes before it arrives.
  server.now = next.warnAt + 60_000;
  const r = (await state(g.token)).raid;
  expect(r).not.toBeNull();
  expect(r.arriveAt).toBe(next.arriveAt);
  expect(r.arriveAt).toBeGreaterThan(server.now);
  expect(r.arriveAt - r.warnAt).toBe(30 * 60_000);
});
