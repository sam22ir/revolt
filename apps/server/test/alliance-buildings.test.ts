import { baseSiteOk, type AllianceBuildingView, type MapSnapshot } from "@revolt/rules";
import { test } from "vitest";
import { buildNear, call, create, MANY_GUESTS, mine, player, post, team, type Player } from "./alliance-helpers.ts";
import { DAY, type Json, type Server } from "./harness.ts";
import { editBase, getMap, getState } from "./map-helpers.ts";
import { LONG, rows } from "./rows.ts";

/** A tile where an HQ can stand with room around it for a building and a second alliance's HQ, found by trying the map. */
const findHome = async (s: Server, p: Player): Promise<{ x: number; y: number }> => {
  const snap: MapSnapshot = await getMap(s, p.token);
  for (let y = 66; y < snap.size - 12; y += 3)
    for (let x = 12; x < snap.size - 12; x += 3) {
      if (!baseSiteOk(snap.terrainSeed, x, y)) continue;
      if ((await post(s, p, "/v1/alliance/hq", { x, y })).ok === true) return { x, y };
    }
  throw new Error("no home");
};

const DIRS: readonly (readonly [number, number])[] = [
  [1, 0],
  [-1, 0],
  [0, 1],
  [0, -1],
];

/**
 * Puts the player's HQ `distance` tiles from `from`, in the first direction the map accepts (other players' bases and
 * the NPCs move the spots that are free). `confirm` passes the HQ-move confirmation. Returns the direction used.
 */
const placeHqAt = async (s: Server, p: Player, from: { x: number; y: number }, distances: readonly number[], confirm = false): Promise<{ dir: readonly [number, number]; reply: Json }> => {
  const snap: MapSnapshot = await getMap(s, p.token);
  for (const distance of distances)
    for (const [dx, dy] of DIRS) {
      const x = from.x + dx * distance;
      const y = from.y + dy * distance;
      if (!baseSiteOk(snap.terrainSeed, x, y)) continue;
      const reply = await post(s, p, "/v1/alliance/hq", confirm ? { x, y, confirm: true } : { x, y });
      if (reply.ok === true) return { dir: [dx, dy], reply };
    }
  throw new Error("no spot");
};

/** Gives a player spending money and infantry, the way a player with a built economy would have. */
const equip = (s: Server, p: Player, infantry = 500): Promise<void> =>
  editBase(s, p.id, (st) => {
    st.resources = { food: 5000, materiel: 5000, funds: 5000, support: 0, water: 0, fuel: 0 };
    st.troops.infantry = infantry;
  });

const baseOf = async (s: Server, p: Player): Promise<Json> => {
  const row = await s.env.DB.prepare("SELECT state FROM bases WHERE account_id = ?").bind(p.id).first<{ state: string }>();
  return JSON.parse(row?.state ?? "{}");
};

const build = (s: Server, p: Player, building: string, x: number, y: number): Promise<Json> =>
  post(s, p, "/v1/alliance/building/start", { building, x, y });

const donateAll = (s: Server, p: Player, building: string): Promise<Json> =>
  post(s, p, "/v1/alliance/building/donate", { building, offer: { food: 100_000, materiel: 100_000, funds: 100_000, support: 100_000 } });

test("a build runs from the leader's start to the workers that finish it", async () => {
  await rows(MANY_GUESTS, {
    "start is leader only, donation clamps, workers finish the build and go home": async (s, ex) => {
      const t = await team(s, 2, "Build One", "B1");
      const [leader, member] = [t.leader, t.members[0]!];
      await equip(s, leader);
      await equip(s, member);
      const home = await findHome(s, leader);

      ex(await build(s, member, "field_hospital", home.x + 3, home.y), "member start").toMatchObject({ ok: false, reason: "no_permission" });
      ex(await build(s, leader, "nope", home.x + 3, home.y), "unknown").toMatchObject({ ok: false });
      ex(await build(s, leader, "field_hospital", home.x + 1, home.y), "on the headquarters' ground").toMatchObject({ ok: false, reason: "tile_taken" });
      ex((await build(s, leader, "field_hospital", home.x + 40, home.y)).ok, "not connected").toBe(false);
      const { reply: started, at } = await buildNear(s, leader, "field_hospital", home);
      ex(started, "leader start").toMatchObject({ ok: true, alliance: { buildings: [{ building: "field_hospital", status: "building", x: at.x, y: at.y, workersNeed: 40, workersMax: 120 }] } });
      ex(started.alliance.territory.length, "territory").toBeGreaterThan(10);
      ex((await buildNear(s, leader, "field_hospital", home)).reply, "same kind again").toMatchObject({ ok: false, reason: "already_built" });
      const seen: MapSnapshot = await getMap(s, member.token);
      ex(seen.allied, "it stands on the map").toEqual([{ building: "field_hospital", ...at, level: 0, tag: "B1", mine: true }]);
      const stranger = await player(s);
      const theirs: MapSnapshot = await getMap(s, stranger.token);
      ex(theirs.allied, "for everyone").toEqual([{ building: "field_hospital", ...at, level: 0, tag: "B1", mine: false }]);
      const { service } = s.map().host;
      for (const id of [member.id, stranger.id]) ex(service.snapshotWriter(s.now)(id), "the live map says the same").toBe(JSON.stringify(service.snapshot(id, s.now)));
      const spare = s.env.DB.prepare("INSERT INTO alliance_buildings (alliance_id, server, building, x, y, status, donated, workers, started_at) VALUES (?, 'algeria-1', 'shared_store', 1, 1, 'building', '{}', 0, 0)");
      await spare.bind(started.alliance.id).run();
      ex((await buildNear(s, leader, "command_post", home)).reply, "slot cap at level 1").toMatchObject({ ok: false, reason: "slots_full" });
      await s.env.DB.prepare("DELETE FROM alliance_buildings WHERE building = 'shared_store'").run();

      ex(await post(s, member, "/v1/alliance/building/workers", { building: "field_hospital", count: 10 }), "workers before donation").toMatchObject({ ok: false, reason: "not_ready" });
      const donated = await donateAll(s, member, "field_hospital");
      ex(donated, "donate").toMatchObject({ ok: true });
      ex(donated.alliance.buildings[0].donated, "clamped to the need").toMatchObject({ food: 300, materiel: 200, funds: 200, support: 0 });
      ex((await baseOf(s, member)).resources.food, "donor pays only the clamped amount").toBe(4700);
      ex(await post(s, member, "/v1/alliance/building/donate", { building: "field_hospital", offer: { food: 5 } }), "nothing left").toMatchObject({ ok: false, reason: "nothing_offered" });
      ex(await post(s, member, "/v1/alliance/building/donate", { building: "field_hospital", offer: { food: -4 } }), "negative").toMatchObject({ ok: false, reason: "nothing_offered" });

      ex(await post(s, member, "/v1/alliance/building/workers", { building: "field_hospital", count: 0 }), "zero").toMatchObject({ ok: false, reason: "bad_amount" });
      await editBase(s, member.id, (st) => (st.troops.infantry = 10));
      ex(await post(s, member, "/v1/alliance/building/workers", { building: "field_hospital", count: 40 }), "short of troops").toMatchObject({ ok: false, reason: "not_enough_troops" });
      await equip(s, member);
      const send = (p: Player, count: number): Promise<Json> => post(s, p, "/v1/alliance/building/workers", { building: "field_hospital", count });
      const site = async (): Promise<AllianceBuildingView> => (await mine(s, leader)).alliance!.buildings![0]!;
      const sent = await send(member, 20);
      ex(sent, "the first ones leave").toMatchObject({ ok: true, state: { troops: { infantry: 480 }, marches: [{ work: { building: "field_hospital" }, troops: { infantry: 20 }, outcome: null }] } });
      ex(sent.alliance.buildings[0], "on the way").toMatchObject({ workersOnWay: 20, finishAt: null });
      const [column] = sent.alliance.buildings[0].marches;
      ex(column, "their column is on the map").toMatchObject({ mine: true, count: 20, departAt: s.now, id: sent.state.marches[0].id });
      ex((await site()).marches?.[0], "the others see it too").toMatchObject({ mine: false, count: 20 });
      s.now = column.arriveAt - 1;
      ex(await site(), "not there yet").toMatchObject({ workers: 0, finishAt: null });
      s.now = column.arriveAt;
      const alone = await site();
      ex(alone, "twenty of forty: twice the time").toMatchObject({ status: "building", workers: 20, workersOnWay: 0, finishAt: column.arriveAt + 2 * alone.buildMs! });

      const more = await send(leader, 999);
      ex(more.alliance.buildings[0].workersOnWay, "a friend sends as many as find work").toBe(100);
      ex(await send(member, 5), "nobody more finds work").toMatchObject({ ok: false, reason: "crew_full" });
      const friends = more.alliance.buildings[0].marches.find((m: Json) => m.mine);
      s.now = friends.arriveAt;
      const all = await site();
      const left = all.work! - all.workDone!;
      ex(all, "now it is done much sooner").toMatchObject({ workers: 120, finishAt: friends.arriveAt + Math.ceil(left / 120) });
      ex(all.finishAt! < alone.finishAt!, "sooner than alone").toBe(true);

      ex(await post(s, leader, "/v1/intent", { type: "march_hasten", march: friends.id }), "nothing hurries those at work").toMatchObject({ ok: false, reason: "not_moving" });
      const back = await post(s, leader, "/v1/intent", { type: "march_recall", march: friends.id });
      ex(back, "called home").toMatchObject({ ok: true, state: { marches: [{ leaveSiteAt: s.now, outcome: { result: "target_gone" } }] } });
      ex(await site(), "the work they did stays").toMatchObject({ workers: 20, marches: [{ id: column.id }] });
      s.now = (await site()).finishAt!;
      const ended = s.now;
      ex(await site(), "done on time").toMatchObject({ status: "done", level: 1, marches: [] });
      const walking = await getState(s, member.token);
      ex(walking.troops.infantry, "they are walking home").toBe(480);
      ex(walking.marches[0], "as the same march").toMatchObject({ id: column.id, leaveSiteAt: ended, returnAt: ended + (column.arriveAt - column.departAt) });
      ex((await getMap(s, stranger.token) as MapSnapshot).allied?.[0]?.level, "everyone sees it stand").toBe(1);

      s.now += 2 * DAY;
      ex((await getState(s, member.token)).troops.infantry, "troops came home").toBe(500);
      ex((await getState(s, leader.token)).troops.infantry, "and the friend's").toBe(500);
      ex(await post(s, member, "/v1/alliance/building/workers", { building: "field_hospital", count: 3 }), "done").toMatchObject({ ok: false, reason: "build_done" });
      ex(await post(s, member, "/v1/alliance/building/donate", { building: "command_post", offer: { food: 1 } }), "no such build").toMatchObject({ ok: false, reason: "no_build" });
    },
  });
}, LONG);

test("claims: other alliances' territory blocks HQs and builds; the spot must connect", async () => {
  await rows(MANY_GUESTS, {
    "first claim wins on HQs and on build spots": async (s, ex) => {
      const a = await team(s, 1, "Claim A", "CA");
      const b = await team(s, 1, "Claim B", "CB");
      await equip(s, a.leader);
      await equip(s, b.leader);
      const home = await findHome(s, a.leader);
      const [dx, dy] = (await placeHqAt(s, b.leader, home, [8, 9, 10, 7])).dir;
      const between = { x: home.x + 4 * dx, y: home.y + 4 * dy };
      // Seven tiles out from B's HQ, sideways: inside the map, clear of A's claim, and not touching B's territory.
      const hqB = { x: home.x + 8 * dx, y: home.y + 8 * dy };
      const far = { x: hqB.x + 7 * dy, y: hqB.y + 7 * dx };
      ex(await post(s, b.leader, "/v1/alliance/hq", { x: between.x, y: between.y }), "b's HQ inside a's territory").toMatchObject({ ok: false, reason: "tile_taken" });
      ex((await buildNear(s, a.leader, "field_hospital", home)).reply, "a builds").toMatchObject({ ok: true });
      ex(await build(s, b.leader, "field_hospital", between.x, between.y), "b on a's claim").toMatchObject({ ok: false, reason: "tile_taken" });
      ex(await build(s, b.leader, "command_post", far.x, far.y), "outside b's territory").toMatchObject({ ok: false, reason: "not_connected" });
    },
  });
}, LONG);

test("moving the HQ warns first, then loses the buildings and sends workers home; disband ends the alliance", async () => {
  await rows(MANY_GUESTS, {
    "the warning changes nothing; confirmed, buildings and in-flight workers go home; only the leader disbands": async (s, ex) => {
      const t = await team(s, 2, "Move Dd", "MD");
      const [leader, member] = [t.leader, t.members[0]!];
      await equip(s, leader);
      await equip(s, member);
      const home = await findHome(s, leader);
      await buildNear(s, leader, "field_hospital", home);
      await donateAll(s, member, "field_hospital");
      await post(s, member, "/v1/alliance/building/workers", { building: "field_hospital", count: 40 });
      ex((await baseOf(s, member)).troops.infantry, "sent").toBe(460);

      s.now += 60 * DAY;
      let warned: Json = null;
      for (const [dx, dy] of DIRS) if (warned?.reason !== "buildings_will_be_lost") warned = await post(s, leader, "/v1/alliance/hq", { x: home.x + 12 * dx, y: home.y + 12 * dy });
      ex(warned, "warning").toMatchObject({ ok: false, reason: "buildings_will_be_lost", buildings: ["field_hospital"] });
      ex((await mine(s, leader)).alliance?.buildings?.length, "nothing changed").toBe(1);
      ex((await mine(s, leader)).alliance?.hq, "hq unchanged").toEqual(home);

      const { reply: moved } = await placeHqAt(s, leader, home, [12, 13, 14, 15, 16], true);
      ex(moved, "confirmed").toMatchObject({ ok: true, buildingsLost: ["field_hospital"], zonesKept: [], zonesReturned: [] });
      ex(moved.alliance.buildings, "buildings gone").toEqual([]);
      ex((await getState(s, member.token)).troops.infantry, "workers home").toBe(500);

      ex(await call(s, member, "POST", "/v1/alliance/disband", {}), "member disband").toMatchObject({ ok: false, reason: "no_permission" });
      const ended = await post(s, leader, "/v1/alliance/disband", {});
      ex(ended, "leader disband").toMatchObject({ ok: true, alliance: null });
      ex((await mine(s, member)).alliance, "member left").toBeNull();
      const left = await s.env.DB.prepare("SELECT (SELECT COUNT(*) FROM alliances WHERE id = ?) AS a, (SELECT COUNT(*) FROM alliance_members WHERE alliance_id = ?) AS m").bind(t.allianceId, t.allianceId).first<{ a: number; m: number }>();
      ex(left, "rows gone").toEqual({ a: 0, m: 0 });
      ex((await create(s, await player(s), "Move Dd", "MD")).ok, "name free again").toBe(true);
    },
  });
}, LONG);

test("a leader who leaves as the last member ends the alliance and its buildings", async () => {
  await rows(MANY_GUESTS, {
    "the buildings and the treasury go with the alliance": async (s, ex) => {
      const t = await team(s, 1, "Lone Hq", "LH");
      await equip(s, t.leader);
      const home = await findHome(s, t.leader);
      ex((await buildNear(s, t.leader, "field_hospital", home)).reply, "built").toMatchObject({ ok: true });
      ex(await post(s, t.leader, "/v1/alliance/leave", {}), "leave").toMatchObject({ ok: true, alliance: null });
      const left = await s.env.DB.prepare(
        "SELECT (SELECT COUNT(*) FROM alliance_buildings WHERE alliance_id = ?) AS b, (SELECT COUNT(*) FROM alliance_treasury WHERE alliance_id = ?) AS t",
      )
        .bind(t.allianceId, t.allianceId)
        .first<{ b: number; t: number }>();
      ex(left, "rows gone").toEqual({ b: 0, t: 0 });
    },
  });
}, LONG);
