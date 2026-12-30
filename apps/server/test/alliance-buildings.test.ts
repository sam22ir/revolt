import { baseSiteOk, type MapSnapshot } from "@revolt/rules";
import { test } from "vitest";
import { call, create, MANY_GUESTS, mine, player, post, team, type Player } from "./alliance-helpers.ts";
import { DAY, type Json, type Server } from "./harness.ts";
import { editBase, getMap, getState } from "./map-helpers.ts";
import { LONG, rows } from "./rows.ts";

/** A tile where an HQ can stand with room around it for a building and a second alliance's HQ, found by trying the map. */
const findHome = async (s: Server, p: Player): Promise<{ x: number; y: number }> => {
  const snap: MapSnapshot = await getMap(s, p.token);
  for (let y = 12; y < snap.size - 12; y += 3)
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
      const at = { x: home.x + 2, y: home.y };

      ex(await build(s, member, "field_hospital", at.x, at.y), "member start").toMatchObject({ ok: false, reason: "no_permission" });
      ex(await build(s, leader, "nope", at.x, at.y), "unknown").toMatchObject({ ok: false, reason: "unknown_building" });
      ex(await build(s, leader, "radio_tower", at.x, at.y), "wrong era").toMatchObject({ ok: false, reason: "wrong_era" });
      ex(await build(s, leader, "field_hospital", home.x + 40, home.y), "not connected").toMatchObject({ ok: false, reason: "not_connected" });
      const started = await build(s, leader, "field_hospital", at.x, at.y);
      ex(started, "leader start").toMatchObject({ ok: true, alliance: { buildings: [{ building: "field_hospital", status: "building", x: at.x, y: at.y }] } });
      ex(started.alliance.territory.length, "territory").toBeGreaterThan(10);
      ex(await build(s, leader, "field_hospital", at.x - 1, at.y), "same kind again").toMatchObject({ ok: false, reason: "already_built" });
      const spare = s.env.DB.prepare("INSERT INTO alliance_buildings (alliance_id, server, building, x, y, status, donated, workers, started_at) VALUES (?, 'algeria-1', 'shared_store', 1, 1, 'building', '{}', 0, 0)");
      await spare.bind(started.alliance.id).run();
      ex(await build(s, leader, "command_post", at.x + 1, at.y), "slot cap at level 1").toMatchObject({ ok: false, reason: "slots_full" });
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
      const sent = await post(s, member, "/v1/alliance/building/workers", { building: "field_hospital", count: 999 });
      ex(sent, "sends what the build wants").toMatchObject({ ok: true });
      ex(sent.alliance.buildings[0].workersOnWay, "on the way").toBe(40);
      ex(await post(s, member, "/v1/alliance/building/workers", { building: "field_hospital", count: 5 }), "nothing more wanted").toMatchObject({ ok: false, reason: "nothing_offered" });
      ex((await baseOf(s, member)).troops.infantry, "troops left the base").toBe(460);

      const [column] = sent.alliance.buildings[0].marches;
      ex(column, "their column is on the map").toMatchObject({ mine: true, count: 40, departAt: s.now });
      ex((await mine(s, leader)).alliance?.buildings?.[0]?.marches?.[0], "the others see it too").toMatchObject({ mine: false, count: 40 });
      s.now = column.arriveAt - 1;
      ex((await mine(s, leader)).alliance?.buildings?.[0], "not there yet").toMatchObject({ workers: 0, finishAt: null });
      s.now = column.arriveAt + 5000;
      const busy = (await mine(s, leader)).alliance?.buildings?.[0];
      ex(busy, "all there: they build").toMatchObject({ status: "building", workers: 40, workersOnWay: 0, finishAt: column.arriveAt + busy!.buildMs! });
      s.now = busy!.finishAt!;
      ex((await mine(s, leader)).alliance?.buildings?.[0], "done on time").toMatchObject({ status: "done", level: 1, marches: [] });
      const walking = await getState(s, member.token);
      ex(walking.troops.infantry, "they are walking home").toBe(460);
      ex(walking.marches[0], "as a march of their own").toMatchObject({ work: { building: "field_hospital" }, returnAt: s.now + (column.arriveAt - column.departAt) });

      s.now += 2 * DAY;
      const done = (await mine(s, member)).alliance?.buildings?.[0];
      ex(done, "built").toMatchObject({ status: "done", workers: 40, workersOnWay: 0 });
      ex((await getState(s, member.token)).troops.infantry, "troops came home").toBe(500);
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
      ex(await build(s, a.leader, "field_hospital", home.x + 2 * dx, home.y + 2 * dy), "a builds").toMatchObject({ ok: true });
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
      await build(s, leader, "field_hospital", home.x + 2, home.y);
      await donateAll(s, member, "field_hospital");
      await post(s, member, "/v1/alliance/building/workers", { building: "field_hospital", count: 40 });
      ex((await baseOf(s, member)).troops.infantry, "sent").toBe(460);

      s.now += 60 * DAY;
      const warned = await post(s, leader, "/v1/alliance/hq", { x: home.x, y: home.y + 6 });
      ex(warned, "warning").toMatchObject({ ok: false, reason: "buildings_will_be_lost", buildings: ["field_hospital"] });
      ex((await mine(s, leader)).alliance?.buildings?.length, "nothing changed").toBe(1);
      ex((await mine(s, leader)).alliance?.hq, "hq unchanged").toEqual(home);

      const { reply: moved } = await placeHqAt(s, leader, home, [6, 7, 8, 9, 10], true);
      ex(moved, "confirmed").toMatchObject({ ok: true, buildingsLost: ["field_hospital"], zonesKept: [], zonesReturned: [] });
      ex(moved.alliance.buildings, "buildings gone").toEqual([]);
      ex((await baseOf(s, member)).troops.infantry, "workers home").toBe(500);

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
      ex(await build(s, t.leader, "field_hospital", home.x + 2, home.y), "built").toMatchObject({ ok: true });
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
