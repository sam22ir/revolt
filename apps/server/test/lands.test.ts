import { baseSiteOk, SAIL_MS, type MapSnapshot } from "@revolt/rules";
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
/** The leader's headquarters somewhere in their own land. */
const settle = async (p: Player): Promise<{ x: number; y: number }> => {
  const snap: MapSnapshot = await getMap(s, p.token);
  for (let y = 40; y < snap.size - 40; y += 3)
    for (let x = 40; x < snap.size - 40; x += 3) if (baseSiteOk(snap.terrainSeed, x, y) && (await post(s, p, "/v1/alliance/hq", { x, y })).ok === true) return { x, y };
  throw new Error("no home");
};

test("another land can be looked at without a camp there, and the world says what it holds", async () => {
  const p = await player(s);
  await getMap(s, p.token);
  const other = await get(p, "/v1/map?land=vietnam");
  expect(other).toMatchObject({ map: "vietnam-1", bases: [] });
  expect(other.geography.roads.length).toBeGreaterThan(0);
  expect((await get(p, "/v1/map?land=vietnam")).terrainSeed).toBe(other.terrainSeed);
  expect((await s.request("GET", "/v1/map?land=mars", { token: p.token })).status).toBe(400);
  const { lands } = await get(p, "/v1/world");
  expect(lands.find((l: Json) => l.land === "algeria")).toEqual({ land: "algeria", open: true, home: true, here: true, camps: 1, freed: 0, alliances: 0 });
  expect(lands.find((l: Json) => l.land === "vietnam")).toMatchObject({ home: false, here: false, camps: 0 });
}, LONG);

test("a camp sails: gone from the old map, standing on the new, paid for, and poorer for being abroad", async () => {
  const p = await player(s);
  await equip(p);
  await getMap(s, p.token);
  expect(await move(p, { land: "algeria" })).toMatchObject({ ok: false, reason: "same_land" });
  expect(await move(p, { alliance: true })).toMatchObject({ ok: false, reason: "not_member" });
  const r = await move(p, { land: "vietnam" });
  expect(r).toMatchObject({ ok: true, account: { background: "algeria", land: "vietnam" }, state: { abroad: true } });
  expect(r.state.resources.food).toBeLessThan(5000);
  const here = await getMap(s, p.token);
  expect([here.map, here.bases.filter((b) => b.mine).map((b) => ({ x: b.x, y: b.y }))]).toEqual(["vietnam-1", [r.at]]);
  expect((await get(p, "/v1/map?land=algeria")).bases).toEqual([]);
  expect(await move(p, { land: "algeria" })).toMatchObject({ ok: false, reason: "moved_lately" });
  s.now += DAY;
  await equip(p);
  const back = await move(p, { land: "algeria" });
  expect(back.ok).toBe(true);
  expect(back.state.abroad).toBeUndefined();
}, LONG);

test("the alliance's ground takes a member of another land in, without the price, and for a day after it is lost", async () => {
  const leader = await player(s);
  await equip(leader);
  const t = await create(s, leader);
  await settle(leader);
  const guest = await player(s);
  await equip(guest);
  await getMap(s, guest.token);
  expect((await move(guest, { land: "vietnam" })).ok).toBe(true);
  expect((await join(s, guest, t.alliance.id)).ok, "one alliance, several lands").toBe(true);
  // A player whose home is the other land.
  await s.env.DB.prepare("UPDATE accounts SET home = 'vietnam' WHERE id = ?").bind(guest.id).run();
  expect((await getState(s, guest.token)).abroad).toBeUndefined();
  s.now += DAY;
  await equip(guest);
  const r = await move(guest, { alliance: true });
  expect(r).toMatchObject({ ok: true, account: { land: "algeria" } });
  expect(r.state.abroad, "sheltered").toBeUndefined();
  const { territory, land } = (await mine(s, guest)).alliance!;
  expect(land).toBe("algeria");
  expect(territory).toContainEqual(r.at);
  s.now += 20 * HOUR;
  await mine(s, guest);
  s.now += 20 * HOUR;
  expect((await getState(s, guest.token)).abroad, "seen on the ground, so still sheltered").toBeUndefined();
  await post(s, guest, "/v1/alliance/leave");
  s.now += DAY;
  expect((await getState(s, guest.token)).abroad).toBe(true);
}, LONG);

test("workers and guards for another land sail first", async () => {
  const leader = await player(s);
  await equip(leader);
  const t = await create(s, leader);
  const hq = await settle(leader);
  const far = await player(s);
  await equip(far);
  await getMap(s, far.token);
  await move(far, { land: "vietnam" });
  await join(s, far, t.alliance.id);
  await s.env.DB
    .prepare("INSERT INTO alliance_buildings (alliance_id, server, building, x, y, status, donated, workers, started_at) VALUES (?, 'algeria-1', 'lantern_1', ?, ?, 'building', '{\"food\":999,\"materiel\":999,\"funds\":999}', 0, 0)")
    .bind(t.alliance.id, hq.x + 4, hq.y)
    .run();
  const sent = await post(s, far, "/v1/alliance/building/workers", { building: "lantern_1", count: 20 });
  expect(sent.ok).toBe(true);
  const w = sent.alliance.buildings[0].marches[0];
  expect(w.departAt).toBe(s.now + SAIL_MS);
  s.now = w.arriveAt + 10 * 60_000;
  const { alliance } = await mine(s, far);
  expect(alliance?.buildings?.[0]).toMatchObject({ status: "done", level: 1 });
  expect((await getState(s, far.token)).marches[0], "on the other land's map").toMatchObject({ land: "algeria", work: { building: "lantern_1" } });
  const g = await post(s, far, "/v1/alliance/guard", { handle: leader.handle, troops: { infantry: 30 } });
  expect(g.ok).toBe(true);
  const march = g.state.marches.find((m: Json) => m.guard !== undefined);
  expect(march.land).toBe("algeria");
  expect(march.arriveAt - march.departAt).toBeGreaterThan(SAIL_MS);
}, LONG);

test("names, alliances and rankings belong to the whole world", async () => {
  const [a, b] = [await player(s), await player(s)];
  await equip(b);
  await getMap(s, b.token);
  await move(b, { land: "vietnam" });
  await create(s, a, "Free Lands", "FL");
  expect(await create(s, b, "free lands", "XX")).toMatchObject({ ok: false, reason: "name_taken" });
  expect(await create(s, b, "Other", "FL")).toMatchObject({ ok: false, reason: "tag_taken" });
  expect((await get(b, "/v1/alliances?q=free")).alliances).toHaveLength(1);
  expect((await post(s, a, "/v1/account/name", { name: "Amina" })).ok).toBe(true);
  expect(await post(s, b, "/v1/account/name", { name: "amina" })).toMatchObject({ ok: false, reason: "name_taken" });
  await get(a, "/v1/leaderboard?board=power");
  const board = await get(b, "/v1/leaderboard?board=power");
  expect(board.entries.length).toBe(2);
}, LONG);

test("an expedition: tents in another land, a march from them, and home again", async () => {
  const p = await player(s);
  const send = (b: object) => post(s, p, "/v1/expedition", b);
  await getMap(s, p.token);
  const troops = (infantry: number) => ({ infantry, sniper: 0, tank: 0, truck: 0 });
  await equip(p);
  expect(await send({ land: "algeria", troops: troops(10) })).toMatchObject({ ok: false, reason: "same_land" });
  await editBase(s, p.id, (st) => void ((st.levels as Record<string, number>).hq = 3));
  expect(await send({ land: "vietnam", troops: troops(10) })).toMatchObject({ ok: false, reason: "expedition_hq" });
  expect((await get(p, "/v1/map?land=vietnam")).outposts, "nothing is pitched for a refusal").toBeUndefined();
  await editBase(s, p.id, (st) => void ((st.levels as Record<string, number>).hq = 6));
  const r = await send({ land: "vietnam", troops: troops(150) });
  expect(r).toMatchObject({ ok: true, state: { troops: { infantry: 50 }, expedition: { land: "vietnam", troops: { infantry: 150 } } } });
  const there = await get(p, "/v1/map?land=vietnam");
  expect(there.outposts).toEqual([{ tag: expect.any(String), ...r.state.expedition.at, mine: true, alliance: null, home: "algeria" }]);
  expect((await getMap(s, p.token)).outposts).toBeUndefined();
  const target = there.npcs.filter((n: Json) => n.level === 1).sort((a: Json, b: Json) => Math.hypot(a.x - there.outposts[0].x, a.y - there.outposts[0].y) - Math.hypot(b.x - there.outposts[0].x, b.y - there.outposts[0].y))[0];
  const march = () => post(s, p, "/v1/intent", { type: "march", target: target.id, troops: troops(100), land: "vietnam" });
  expect(await march()).toMatchObject({ ok: false, reason: "no_expedition" });
  s.now += SAIL_MS;
  const out = await march();
  expect(out).toMatchObject({ ok: true, state: { troops: { infantry: 50 }, expedition: { troops: { infantry: 50 } }, marches: [{ land: "vietnam", expedition: true, from: r.state.expedition.at }] } });
  expect(await post(s, p, "/v1/expedition/home")).toMatchObject({ ok: false, reason: "marches_out" });
  expect(await move(p, { land: "vietnam" })).toMatchObject({ ok: false, reason: "marches_out" });
  s.now = out.state.marches[0].returnAt + 1000;
  await get(p, "/v1/map?land=vietnam");
  const after = await getState(s, p.token);
  expect(after.marches).toEqual([]);
  expect(after.expedition!.troops.infantry).toBeGreaterThan(120);
  expect((await get(p, "/v1/reports")).reports[0].target.level).toBe(1);
  expect(await move(p, { land: "vietnam" })).toMatchObject({ ok: false, reason: "expedition_out" });
  expect(await post(s, p, "/v1/expedition/home")).toMatchObject({ ok: true });
  expect((await get(p, "/v1/map?land=vietnam")).outposts).toBeUndefined();
  s.now += SAIL_MS;
  const home = await getState(s, p.token);
  expect([home.expedition, home.troops.infantry]).toEqual([undefined, 50 + after.expedition!.troops.infantry]);
}, LONG);
