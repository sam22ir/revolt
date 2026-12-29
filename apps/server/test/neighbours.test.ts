import {
  baseSiteOk,
  CALL_FIRST_MS,
  CALL_WAITS_MS,
  FRIEND_FROM,
  NEIGHBOUR_ALLIES,
  NEIGHBOUR_REACH,
  NEIGHBOURS_EACH,
  neighbourCount,
  RALLY_GATHER_OPTIONS_MS,
  regionsOf,
  STRONGHOLD_LEVEL,
  thanksFor,
  tilesApart,
  ZERO_TROOPS,
  type MapSnapshot,
} from "@revolt/rules";
import { afterEach, beforeEach, describe, expect, test } from "vitest";
import { HOUR, MIN, startServer, type Json, type Server, type TestSocket } from "./harness.ts";
import { fighter } from "./live-helpers.ts";
import { editBase, getMap, getState, intent, march } from "./map-helpers.ts";
import { body } from "./harness.ts";

const LONG = 60_000;
let server: Server;
beforeEach(async () => {
  server = await startServer();
  server.neighbours = true;
});
afterEach(() => server.dispose());

/** Opens the map for a player, as the app does: from then on somebody is looking. */
const look = async (token: string): Promise<TestSocket> => {
  const res = await server.request("GET", "/v1/map/ws", { headers: { upgrade: "websocket", "sec-websocket-protocol": `revolt.v1, auth.${token}` } });
  return server.map().sockets[Number(res.headers.get("x-test-socket"))]!;
};
/** Lets the map live until `until`, waking it when it asked to be. */
const live = async (until: number): Promise<void> => {
  for (let i = 0; i < 2000 && server.now < until; i++) {
    const at = server.map().alarmAt;
    server.now = Math.min(until, at === null ? until : Math.max(server.now + 1000, at + server.now));
    await server.fireAlarm();
  }
};
const armed = async (id: string): Promise<void> =>
  editBase(server, id, (s) => {
    s.troops.infantry = 4000;
  });

describe("the neighbours", () => {
  test("a new map has them, on ground of their own, with company for every player", async () => {
    const f = await fighter(server);
    const snap = await getMap(server, f.token);
    const camps = snap.neighbours!.camps;
    expect(camps.length).toBe(neighbourCount(1));
    expect(new Set(camps.map((c) => c.name)).size).toBe(camps.length);
    expect(new Set(camps.map((c) => c.ally)).size).toBe(NEIGHBOUR_ALLIES.length);
    const mine = snap.bases.find((b) => b.mine)!;
    expect(camps.filter((c) => tilesApart(c, mine) <= NEIGHBOUR_REACH).length).toBeGreaterThanOrEqual(NEIGHBOURS_EACH);
    for (const c of camps) expect(baseSiteOk(snap.terrainSeed, c.x, c.y), `${c.x},${c.y}`).toBe(true);
    const all = [...camps, ...snap.bases, ...snap.npcs, ...snap.sites!, ...snap.villages!];
    for (const c of camps) expect(all.filter((p) => p !== c && tilesApart(p, c) <= 2), c.id).toEqual([]);
    // Fortresses stand clear of everything.
    const forts = snap.npcs.filter((n) => n.region !== null);
    expect(forts.length).toBe(regionsOf(snap.terrainSeed).length);
  }, LONG);

  test("nobody looking: they sleep, and only grow", async () => {
    const f = await fighter(server);
    const before = (await getMap(server, f.token)).neighbours!;
    await live(server.now + 6 * HOUR);
    server.now += 60 * HOUR;
    const after = (await getMap(server, f.token)).neighbours!;
    expect(after.marches).toEqual([]);
    const levels = (v: typeof before): number => v.camps.reduce((n, c) => n + c.level, 0);
    expect(levels(after)).toBeGreaterThan(levels(before));
  }, LONG);

  test("somebody looking: they march on posts and take them, and only the small message is sent", async () => {
    const f = await fighter(server);
    const socket = await look(f.token);
    const start = socket.received.length;
    await live(server.now + 30 * MIN);
    const got = socket.received.slice(start) as Json[];
    const small = got.filter((m) => m.type === "neighbours");
    expect(small.length).toBeGreaterThan(5);
    expect(small.some((m) => m.neighbours.marches.length > 0)).toBe(true);
    expect(small.some((m) => m.gone.length > 0)).toBe(true);
    // No busier than its beat, and far smaller than the map.
    expect(got.length).toBeLessThan(30 * 6);
    expect(JSON.stringify(small[0]).length).toBeLessThan(JSON.stringify(socket.received[0]).length / 4);
    // The messages add up to the map the server would send whole.
    const snap = socket.received[0].snapshot as MapSnapshot;
    let npcs = [...snap.npcs];
    for (const m of got) {
      if (m.type === "map") npcs = m.snapshot.npcs;
      if (m.type === "neighbours") npcs = [...npcs.filter((n) => !m.gone.includes(n.id)), ...m.npcs];
    }
    const now = await getMap(server, f.token);
    expect(npcs.map((n) => n.id).sort()).toEqual(now.npcs.map((n) => n.id).sort());
  }, LONG);

  test("a camp calls for help; the player drives the raiders off and is thanked", async () => {
    const f = await fighter(server);
    await armed(f.id);
    await look(f.token);
    await live(server.now + CALL_FIRST_MS + MIN);
    const snap = await getMap(server, f.token);
    const raiders = snap.npcs.find((n) => n.camp !== undefined)!;
    expect(raiders).toBeDefined();
    const camp = snap.neighbours!.camps.find((c) => c.id === raiders.camp)!;
    expect(tilesApart(raiders, camp)).toBeLessThanOrEqual(4);
    const sent = await march(server, f.token, raiders.id, { ...ZERO_TROOPS, infantry: 1000 });
    expect(sent.ok).toBe(true);
    // The raiders wait for the player's column even past their own time.
    server.now = raiders.until! + 1;
    await live(Math.max(server.now, sent.state.marches[0].arriveAt) + 1000);
    const state = await getState(server, f.token);
    const parcel = state.gifts.parcels.find((p: Json) => p.from === "neighbour");
    expect(parcel).toMatchObject({ camp: camp.name, ally: camp.ally, reward: thanksFor(raiders.level) });
    expect(state.friends).toEqual({ [String(camp.ally)]: 1 });
    expect((await getMap(server, f.token)).npcs.some((n) => n.id === raiders.id)).toBe(false);
    const opened = await body(await intent(server, f.token, { type: "open_gift", gift: "parcel", id: parcel.id }));
    expect(opened).toMatchObject({ ok: true, reward: parcel.reward });
    expect(opened.state.items).toMatchObject(parcel.reward.items);
    expect(await body(await intent(server, f.token, { type: "open_gift", gift: "parcel", id: parcel.id }))).toMatchObject({ ok: false, reason: "no_parcel" });
  }, LONG);

  test("nobody comes: the camp loses and smokes for a while", async () => {
    const f = await fighter(server);
    await look(f.token);
    await live(server.now + CALL_FIRST_MS + MIN);
    const raiders = (await getMap(server, f.token)).npcs.find((n) => n.camp !== undefined)!;
    await live(server.now + CALL_WAITS_MS + MIN);
    const snap = await getMap(server, f.token);
    expect(snap.npcs.some((n) => n.id === raiders.id)).toBe(false);
    expect(snap.neighbours!.camps.find((c) => c.id === raiders.camp)!.hurtUntil).toBeGreaterThan(server.now);
  }, LONG);

  test("their alliances take a fortress each: the region is free for everyone, under their flag", async () => {
    const f = await fighter(server);
    const socket = await look(f.token);
    await live(server.now + 3 * HOUR);
    const snap = await getMap(server, f.token);
    const held = snap.liberations.filter((l) => l.until === null);
    expect(held.length).toBeGreaterThan(0);
    expect(held.length).toBeLessThanOrEqual(NEIGHBOUR_ALLIES.length);
    for (const l of held) expect(l.alliance).toBe(NEIGHBOUR_ALLIES[l.ally!]!.tag);
    expect(socket.received.some((m: Json) => m.type === "map" && m.snapshot.liberations.length > 0)).toBe(true);
    const world = await body(await server.request("GET", "/v1/state", { token: f.token }));
    expect(world.liberations.length).toBe(held.length);
  }, LONG);

  test("friends march along with a rally, and everyone who won finds a parcel", async () => {
    const f = await fighter(server);
    await armed(f.id);
    await editBase(server, f.id, (s) => {
      s.friends = Object.fromEntries(NEIGHBOUR_ALLIES.map((_, i) => [String(i), FRIEND_FROM]));
    });
    const snap = await getMap(server, f.token);
    const mine = snap.bases.find((b) => b.mine)!;
    const fort = snap.npcs.filter((n) => n.level === STRONGHOLD_LEVEL).sort((a, b) => tilesApart(a, mine) - tilesApart(b, mine))[0]!;
    // Straight to the map: whether an alliance may attack this region is another test's question.
    const viewer = { accountId: f.id, handle: "x", allianceId: "al", allianceTag: "AAA" };
    const r = await server.map().host.run(server.now, (s) => s.startRally(viewer, fort.id, { ...ZERO_TROOPS, infantry: 900 }, RALLY_GATHER_OPTIONS_MS[0]!, server.now));
    expect("ok" in r && r.ok).toBe(true);
    const rally = server.map().host.service.snapshot(f.id, server.now).rallies[0]!;
    expect(rally.friends!.camps).toBeGreaterThan(0);
    expect(rally.friends!.fighters).toBeGreaterThan(0);
    await live(rally.returnAt + MIN);
    const state = await getState(server, f.token);
    expect(state.gifts.parcels.some((p: Json) => p.from === "fortress")).toBe(true);
    expect(server.map().sql.exec("SELECT 1 FROM neighbour_marches WHERE rally_id IS NOT NULL")).toEqual([]);
  }, LONG);
});

describe("gifts and speed-ups", () => {
  test("the state says what waits; a day's gift and a crate open once", async () => {
    const f = await fighter(server);
    const s = await body(await server.request("GET", "/v1/state", { token: f.token }));
    expect(s.gifts).toMatchObject({ daily: { index: 0, ready: true }, crate: { readyAt: 0 }, parcels: [{ id: "welcome" }] });
    expect(s.gifts.nextDayAt).toBeGreaterThan(server.now);
    for (const gift of ["daily", "crate"]) {
      expect(await body(await intent(server, f.token, { type: "open_gift", gift }))).toMatchObject({ ok: true });
      expect((await body(await intent(server, f.token, { type: "open_gift", gift }))).ok).toBe(false);
    }
    expect((await intent(server, f.token, { type: "open_gift", gift: "yours" })).status).toBe(400);
  }, LONG);

  test("speed-ups finish a job and leave the bag", async () => {
    const f = await fighter(server);
    await editBase(server, f.id, (s) => {
      s.items = { build_60: 2, any_5: 1 };
      s.queue = { building: "farm", toLevel: 2, startedAt: server.now, endsAt: server.now + 50 * MIN };
      s.levels.farm = 1;
    });
    const r = await body(await intent(server, f.token, { type: "use_items", job: "upgrade", items: { build_60: 1, any_5: 1 } }));
    expect(r).toMatchObject({ ok: true, appliedMs: 50 * MIN, used: { build_60: 1 } });
    const after = await getState(server, f.token);
    expect(after.levels.farm).toBe(2);
    expect(after.items).toEqual({ build_60: 1, any_5: 1 });
    expect(await body(await intent(server, f.token, { type: "use_items", job: "upgrade", items: { build_60: 1 } }))).toMatchObject({ ok: false, reason: "no_speedup_job" });
    expect((await intent(server, f.token, { type: "use_items", job: "upgrade", items: { gold: 1 } })).status).toBe(400);
  }, LONG);
});
