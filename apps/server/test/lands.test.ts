import { BACKGROUND_IDS, baseSiteOk, EXPEDITION_TRIP_MS, geographyOf, landAt, type BackgroundId, type MapSnapshot } from "@revolt/rules";
import { afterEach, beforeEach, expect, test } from "vitest";
import { create, join, MANY_GUESTS, mine, player, post, type Player } from "./alliance-helpers.ts";
import { body, DAY, HOUR, startServer, type Json, type Server } from "./harness.ts";
import { editBase, getMap, getState } from "./map-helpers.ts";
import { LONG } from "./rows.ts";

let s: Server;
beforeEach(async () => {
  s = await startServer(MANY_GUESTS);
});
afterEach(() => s.dispose());

const get = async (p: Player, path: string): Promise<Json> => body(await s.request("GET", path, { token: p.token }));
const equip = (p: Player): Promise<void> =>
  editBase(s, p.id, (st) => {
    st.resources = { food: 5000, materiel: 5000, funds: 5000, support: 50, water: 0, fuel: 0 };
    st.troops.infantry = 200;
  });
const move = (p: Player, b: object) => post(s, p, "/v1/land/move", b);
/** The leader's headquarters somewhere in the middle of the map. */
const settle = async (p: Player): Promise<{ x: number; y: number }> => {
  const snap: MapSnapshot = await getMap(s, p.token);
  for (let y = 40; y < snap.size - 40; y += 3)
    for (let x = 40; x < snap.size - 40; x += 3) if (baseSiteOk(snap.terrainSeed, x, y) && (await post(s, p, "/v1/alliance/hq", { x, y })).ok === true) return { x, y };
  throw new Error("no home");
};

/** Carries the camp to free ground of a land, trying places until one is free. */
const moveTo = async (p: Player, land: BackgroundId): Promise<Json> => {
  const snap: MapSnapshot = await getMap(s, p.token);
  for (const at of spots(snap, land)) {
    const r = await move(p, at);
    if (r.reason !== "no_room") return r;
  }
  throw new Error("no room");
};
function* spots(snap: MapSnapshot, land: BackgroundId): Generator<{ x: number; y: number }> {
  for (let y = 5; y < snap.size - 5; y += 3) for (let x = 5; x < snap.size - 5; x += 3) if (landAt(snap.terrainSeed, x, y) === land && baseSiteOk(snap.terrainSeed, x, y)) yield { x, y };
}
const stands = async (p: Player): Promise<{ x: number; y: number }> => {
  const b = (await getMap(s, p.token)).bases.find((m) => m.mine)!;
  return { x: b.x, y: b.y };
};

test("players of every land live on one map, each first set down in their own land", async () => {
  const seen = new Map<string, string>();
  for (const land of BACKGROUND_IDS) {
    const r = await body(await s.request("POST", "/v1/guest", { body: { background: land } }));
    const snap = await getMap(s, r.token);
    const own = snap.bases.find((b) => b.mine)!;
    seen.set(land, snap.map);
    expect(landAt(snap.terrainSeed, own.x, own.y), land).toBe(land);
    expect(own.home, "at home nothing needs to be said").toBeUndefined();
    expect(r.account).toMatchObject({ background: land, land });
  }
  expect(new Set(seen.values())).toEqual(new Set(["algeria-1"]));
  expect((await getMap(s, (await player(s)).token)).bases).toHaveLength(4);
}, LONG);

test("a camp is carried over the border: paid for, poorer for being abroad, and home again", async () => {
  const p = await player(s);
  await equip(p);
  await getMap(s, p.token);
  expect(await move(p, { alliance: true })).toMatchObject({ ok: false, reason: "not_member" });
  expect((await s.request("POST", "/v1/land/move", { token: p.token, body: { x: -1, y: 4 } })).status).toBe(400);
  const r = await moveTo(p, "vietnam");
  expect(r).toMatchObject({ ok: true, account: { background: "algeria", land: "vietnam" }, state: { abroad: true } });
  expect(r.state.resources.food).toBeLessThan(5000);
  expect(await stands(p)).toEqual(r.at);
  expect((await getMap(s, p.token)).bases.find((b) => b.mine)!.home, "it keeps the look of home").toBe("algeria");
  expect(await move(p, { x: 90, y: 90 })).toMatchObject({ ok: false, reason: "moved_lately" });
  s.now += DAY;
  await equip(p);
  const back = await moveTo(p, "algeria");
  expect(back.ok).toBe(true);
  expect(back.state.abroad).toBeUndefined();
}, LONG);

test("a camp goes to the free ground nearest to the tapped tile, and nowhere when there is none", async () => {
  const [p, q] = [await player(s), await player(s)];
  await equip(p);
  const snap = await getMap(s, p.token);
  const theirs = await stands(q);
  const lagoon = geographyOf(snap.terrainSeed, snap.size).lagoon;
  const wet = new Set(lagoon.map((t) => `${t.x},${t.y}`));
  const depth = (t: { x: number; y: number }): number => {
    let d = 0;
    while (wet.has(`${t.x + d},${t.y}`) && wet.has(`${t.x - d},${t.y}`) && wet.has(`${t.x},${t.y + d}`) && wet.has(`${t.x},${t.y - d}`)) d++;
    return d;
  };
  const middle = lagoon.reduce((a, b) => (depth(b) > depth(a) ? b : a));
  expect(await move(p, middle)).toMatchObject({ ok: false, reason: "no_room" });
  expect((await getState(s, p.token)).resources.food, "nothing is paid for a refusal").toBe(5000);
  const r = await move(p, theirs);
  expect(r).toMatchObject({ ok: true });
  expect(r.at).not.toEqual(theirs);
  expect(Math.max(Math.abs(r.at.x - theirs.x), Math.abs(r.at.y - theirs.y))).toBeLessThanOrEqual(7);
  expect(await stands(q)).toEqual(theirs);
}, LONG);

test("a camp that stood here before the map had three lands pays nothing until it moves", async () => {
  const p = await player(s);
  await equip(p);
  await getMap(s, p.token);
  await moveTo(p, "island");
  await s.env.DB.prepare("UPDATE accounts SET land = NULL, shelter_until = 9000000000000000 WHERE id = ?").bind(p.id).run();
  await getMap(s, p.token);
  expect((await s.env.DB.prepare("SELECT land FROM accounts WHERE id = ?").bind(p.id).first<{ land: string }>())?.land, "known from its tile").toBe("island");
  expect((await getState(s, p.token)).abroad).toBeUndefined();
  s.now += DAY;
  await equip(p);
  expect((await moveTo(p, "vietnam")).state.abroad).toBe(true);
}, LONG);

test("the alliance's ground takes a member of another land in, without the price, and for a day after it is lost", async () => {
  const leader = await player(s);
  await equip(leader);
  const t = await create(s, leader);
  const hq = await settle(leader);
  const guest = await player(s);
  await equip(guest);
  await getMap(s, guest.token);
  expect((await join(s, guest, t.alliance.id)).ok, "one alliance, several lands").toBe(true);
  const here = landAt((await getMap(s, guest.token)).terrainSeed, hq.x, hq.y);
  const other = BACKGROUND_IDS.find((l) => l !== here)!;
  await s.env.DB.prepare("UPDATE accounts SET home = ? WHERE id = ?").bind(other, guest.id).run();
  const r = await move(guest, { alliance: true });
  expect(r).toMatchObject({ ok: true, account: { land: here, background: other } });
  expect(r.state.abroad, "sheltered").toBeUndefined();
  expect((await mine(s, guest)).alliance!.territory).toContainEqual(r.at);
  s.now += 20 * HOUR;
  await mine(s, guest);
  s.now += 20 * HOUR;
  expect((await getState(s, guest.token)).abroad, "seen on the ground, so still sheltered").toBeUndefined();
  await post(s, guest, "/v1/alliance/leave");
  s.now += DAY;
  expect((await getState(s, guest.token)).abroad).toBe(true);
}, LONG);

test("an expedition: tents far away, a march from them, and home again", async () => {
  const p = await player(s);
  await getMap(s, p.token);
  const troops = (infantry: number) => ({ infantry, sniper: 0, tank: 0, truck: 0 });
  await equip(p);
  const send = async (n: number): Promise<Json> => {
    for (const at of spots(await getMap(s, p.token), "vietnam")) {
      const r = await post(s, p, "/v1/expedition", { ...at, troops: troops(n) });
      if (r.reason !== "no_room") return r;
    }
    throw new Error("no room");
  };
  await editBase(s, p.id, (st) => void ((st.levels as Record<string, number>).hq = 3));
  expect(await send(10)).toMatchObject({ ok: false, reason: "expedition_hq" });
  expect((await getMap(s, p.token)).outposts, "nothing is pitched for a refusal").toBeUndefined();
  await editBase(s, p.id, (st) => void ((st.levels as Record<string, number>).hq = 6));
  const r = await send(150);
  expect(r).toMatchObject({ ok: true, state: { troops: { infantry: 50 }, expedition: { troops: { infantry: 150 } } } });
  const trip = r.state.expedition;
  const walking = await getMap(s, p.token);
  expect(walking.outposts, "no tents before anyone is there").toBeUndefined();
  expect(walking.marches, "they are a march, for everyone to see").toEqual([{ id: trip.march, mine: true, from: trip.from, to: trip.at, departAt: s.now, arriveAt: trip.arriveAt, returnAt: trip.arriveAt }]);
  await editBase(s, p.id, (st) => void ((st as Json).items = { march_half: 1 }));
  const hurried = await post(s, p, "/v1/intent", { type: "march_hasten", march: "tents" });
  const arriveAt = s.now + Math.round((trip.arriveAt - s.now) / 2);
  expect(hurried).toMatchObject({ ok: true, state: { expedition: { arriveAt }, items: {} } });
  expect((await getMap(s, p.token)).marches[0]).toMatchObject({ arriveAt });
  const before = s.now;
  s.now = arriveAt;
  const there = await getMap(s, p.token);
  s.now = before;
  const tents = there.outposts![0]!;
  expect(there.marches).toEqual([]);
  expect(there.outposts).toEqual([{ tag: expect.any(String), ...r.state.expedition.at, mine: true, alliance: null, home: "algeria" }]);
  const { service } = s.map().host;
  expect(service.snapshotWriter(s.now)(p.id), "the live map says whose they are too").toBe(JSON.stringify(service.snapshot(p.id, s.now)));
  const target = there.npcs.filter((n) => n.level === 1).sort((a, b) => Math.hypot(a.x - tents.x, a.y - tents.y) - Math.hypot(b.x - tents.x, b.y - tents.y))[0]!;
  const march = () => post(s, p, "/v1/intent", { type: "march", target: target.id, troops: troops(100), tents: true });
  expect(await march()).toMatchObject({ ok: false, reason: "no_expedition" });
  s.now = arriveAt;
  const out = await march();
  expect(out).toMatchObject({ ok: true, state: { troops: { infantry: 50 }, expedition: { troops: { infantry: 50 } }, marches: [{ expedition: true, from: r.state.expedition.at }] } });
  expect(await post(s, p, "/v1/expedition/home")).toMatchObject({ ok: false, reason: "marches_out" });
  expect(await move(p, { x: 90, y: 90 })).toMatchObject({ ok: false, reason: "marches_out" });
  s.now = out.state.marches[0].returnAt + 1000;
  await getMap(s, p.token);
  const after = await getState(s, p.token);
  expect(after.marches).toEqual([]);
  expect(after.expedition!.troops.infantry).toBeGreaterThan(120);
  expect((await get(p, "/v1/reports")).reports[0].target.level).toBe(1);
  expect(await move(p, { x: 90, y: 90 })).toMatchObject({ ok: false, reason: "expedition_out" });
  expect(await post(s, p, "/v1/expedition/home")).toMatchObject({ ok: true });
  const leaving = await getMap(s, p.token);
  expect([leaving.outposts, leaving.marches.length]).toEqual([undefined, 1]);
  s.now += DAY;
  const home = await getState(s, p.token);
  expect([home.expedition, home.troops.infantry]).toEqual([undefined, 50 + after.expedition!.troops.infantry]);
}, LONG);
