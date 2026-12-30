import { ALLIANCE_BUILDINGS, baseSiteOk, GIVE_POINTS, lanternRaidOn, missionDay, SHOP, SPARKS_PER_GIVE, type AllianceBuildings, type LanternRaid, type MapSnapshot } from "@revolt/rules";
import { afterEach, beforeEach, expect, test } from "vitest";
import { loadBuildings } from "../src/db/alliance-buildings.ts";
import { lanternWinStatement } from "../src/db/alliance-lanterns.ts";
import { join, MANY_GUESTS, mine, player, post, team, type Player } from "./alliance-helpers.ts";
import { DAY, HOUR, startServer, type Server } from "./harness.ts";
import { editBase, getMap, getState } from "./map-helpers.ts";
import { LONG } from "./rows.ts";

let s: Server;
beforeEach(async () => {
  s = await startServer(MANY_GUESTS);
});
afterEach(() => s.dispose());

const equip = (p: Player): Promise<void> =>
  editBase(s, p.id, (st) => {
    st.resources = { food: 5000, materiel: 5000, funds: 5000, support: 50, water: 0, fuel: 0 };
    st.troops.infantry = 500;
  });
const home = async (p: Player): Promise<{ x: number; y: number }> => {
  const snap: MapSnapshot = await getMap(s, p.token);
  for (let y = 12; y < snap.size - 12; y += 3)
    for (let x = 12; x < snap.size - 12; x += 3) if (baseSiteOk(snap.terrainSeed, x, y) && (await post(s, p, "/v1/alliance/hq", { x, y })).ok === true) return { x, y };
  throw new Error("no home");
};
const points = (allianceId: string, n: number) =>
  s.env.DB.prepare("INSERT INTO alliance_treasury (alliance_id, donation_points) VALUES (?1, ?2) ON CONFLICT (alliance_id) DO UPDATE SET donation_points = ?2").bind(allianceId, n).run();
const stand = (allianceId: string, building: string, x: number, y: number, level = 1) =>
  s.env.DB
    .prepare("INSERT INTO alliance_buildings (alliance_id, server, building, x, y, status, donated, workers, started_at, completed_at, level) VALUES (?, 'algeria-1', ?, ?, ?, 'done', '{}', 20, 0, 1, ?)")
    .bind(allianceId, building, x, y, level)
    .run();

/** Two lit posts, and the clock an hour before the army reaches the further one. */
const threatened = async (level = 1): Promise<{ t: Awaited<ReturnType<typeof team>>; hq: { x: number; y: number }; raid: LanternRaid }> => {
  const t = await team(s, 2);
  await equip(t.leader);
  const hq = await home(t.leader);
  await points(t.allianceId, 1000);
  await stand(t.allianceId, "lantern_1", hq.x + 5, hq.y);
  await stand(t.allianceId, "lantern_2", hq.x + 9, hq.y, level);
  const state: AllianceBuildings = await loadBuildings(s.env.DB, t.allianceId, hq);
  for (let day = missionDay(s.now, "algeria") + 1; ; day++) {
    const raid = lanternRaidOn(t.allianceId, state, day, "algeria");
    if (raid === null) continue;
    s.now = raid.at - HOUR;
    return { t, hq, raid };
  }
};
const win = (allianceId: string, id: string, x: number, y: number) => s.env.DB.batch([lanternWinStatement(s.env.DB, { id, allianceId, x, y, at: s.now })]);
const view = async (p: Player) => (await mine(s, p)).alliance!;

test("the army is seen on its way; enough victories near the post turn it back and leave a chest for everyone", async () => {
  const { t, hq, raid } = await threatened();
  expect((await view(t.leader)).raid).toEqual({ post: "lantern_2", x: hq.x + 9, y: hq.y, at: raid.at, wins: 0, winsNeeded: 2 });
  await win(t.allianceId, "far", hq.x + 60, hq.y);
  await win(t.allianceId, "one", hq.x + 12, hq.y + 3);
  await win(t.allianceId, "one", hq.x + 12, hq.y + 3);
  expect((await view(t.leader)).raid?.wins, "near ones only, and each once").toBe(1);
  await win(t.allianceId, "two", hq.x + 9, hq.y + 10);
  s.now = raid.at;
  const [a, b] = [await view(t.leader), await view(t.members[0]!)];
  expect(a.raid).toBeNull();
  expect(a.buildings?.find((x) => x.building === "lantern_2")).toMatchObject({ status: "done", level: 1, active: true });
  for (const v of [a, b]) expect(v.chests).toMatchObject([{ kind: "lantern", level: 2 }]);
  await view(t.leader);
  expect((await s.env.DB.prepare("SELECT COUNT(*) AS n FROM alliance_chests").first<{ n: number }>())?.n, "settled once").toBe(1);
}, LONG);

test("without them the post loses a level, then goes dark and can be lit again", async () => {
  const { t, raid } = await threatened(2);
  s.now = raid.at + 1;
  const lantern = async () => (await view(t.leader)).buildings?.find((x) => x.building === "lantern_2");
  expect(await lantern()).toMatchObject({ status: "done", level: 1 });
  s.now += 2 * DAY + 3 * HOUR;
  expect(await lantern()).toMatchObject({ status: "building", level: 0, workers: 0 });
  expect((await view(t.leader)).chests).toEqual([]);
  await equip(t.leader);
  const { food, materiel, funds } = ALLIANCE_BUILDINGS.lantern_2.donation;
  const given = await post(s, t.leader, "/v1/alliance/building/donate", { building: "lantern_2", offer: { food, materiel, funds } });
  expect(given).toMatchObject({ ok: true, state: { sparks: { have: Math.floor((food + materiel + funds) / 40) } } });
  expect((await post(s, t.leader, "/v1/alliance/building/workers", { building: "lantern_2", count: 20 })).ok).toBe(true);
  s.now += HOUR;
  expect(await lantern()).toMatchObject({ status: "done", level: 1 });
}, LONG);

test("the leader places posts one after the other, up to the limit", async () => {
  const t = await team(s, 2);
  await equip(t.leader);
  const hq = await home(t.leader);
  const place = (p: Player, [dx, dy]: readonly [number, number]) => post(s, p, "/v1/alliance/building/start", { building: "lantern", x: hq.x + dx, y: hq.y + dy });
  expect(await place(t.members[0]!, [4, 0])).toMatchObject({ ok: false, reason: "no_permission" });
  const spots = [[4, 0], [0, 4], [-4, 0], [0, -4], [4, 3], [-4, 3], [3, -4]] as const;
  let first = null;
  let i = 0;
  for (; i < spots.length && first === null; i++) {
    const r = await place(t.leader, spots[i]!);
    if (r.ok) first = r;
  }
  expect(first?.alliance).toMatchObject({ lanternSlots: 1, buildings: [{ building: "lantern_1", status: "building" }] });
  const more = [];
  for (; i < spots.length; i++) more.push((await place(t.leader, spots[i]!)).reason);
  expect(more).toContain("lanterns_full");
}, LONG);

test("lessons: marked first gives more, sparks for the giver, the academy opens the next level", async () => {
  const t = await team(s, 2);
  await equip(t.leader);
  const mark = (p: Player, lesson: string | null) => post(s, p, "/v1/alliance/first", { lesson });
  expect(await mark(t.members[0]!, "open_tents")).toMatchObject({ ok: false, reason: "no_permission" });
  expect((await mark(t.leader, "open_tents")).alliance.firstLesson).toBe("open_tents");
  const r = await post(s, t.leader, "/v1/alliance/give", { lesson: "open_tents" });
  expect(r).toMatchObject({ ok: true, state: { sparks: { have: SPARKS_PER_GIVE } }, alliance: { lessons: { open_tents: GIVE_POINTS * 1.2 } } });
  await s.env.DB.prepare("UPDATE alliance_lessons SET points = 500").run();
  const v = await view(t.leader);
  expect([v.maxMembers, v.perks], "room for more is the alliance's, not a perk").toEqual([35, {}]);
  expect(await post(s, t.leader, "/v1/alliance/give", { lesson: "open_tents" })).toMatchObject({ ok: false, reason: "alliance_academy" });
  await stand(t.allianceId, "academy", 1, 1);
  expect((await post(s, t.leader, "/v1/alliance/give", { lesson: "open_tents" })).ok).toBe(true);
  expect((await mark(t.leader, null)).alliance.firstLesson).toBeNull();
}, LONG);

test("the shop takes sparks, keeps its shelves by level and its limits by day", async () => {
  const t = await team(s, 1);
  await equip(t.leader);
  const buy = (offer: string) => post(s, t.leader, "/v1/alliance/shop", { offer });
  expect((await s.request("POST", "/v1/alliance/shop", { token: t.leader.token, body: { offer: "gold" } })).status).toBe(400);
  expect(await buy("quick_quarter")).toMatchObject({ ok: false, reason: "too_few_sparks" });
  await editBase(s, t.leader.id, (st) => void (st.sparks = { have: 200, day: 0, donated: 0, bought: {} }));
  expect(await buy("quick_hour")).toMatchObject({ ok: false, reason: "shop_level" });
  for (let i = 0; i < SHOP.quick_quarter.perDay; i++) expect((await buy("quick_quarter")).ok).toBe(true);
  expect(await buy("quick_quarter")).toMatchObject({ ok: false, reason: "sold_out" });
  expect((await getState(s, t.leader.token)).sparks.have).toBe(200 - SHOP.quick_quarter.price * SHOP.quick_quarter.perDay);
  s.now += DAY;
  expect((await buy("quick_quarter")).ok).toBe(true);
}, LONG);

test("a headquarters that moves a little keeps what still stands on its ground", async () => {
  const t = await team(s, 1);
  await equip(t.leader);
  const hq = await home(t.leader);
  await stand(t.allianceId, "lantern_1", hq.x + 5, hq.y);
  await stand(t.allianceId, "field_hospital", hq.x - 5, hq.y);
  s.now += 2 * HOUR;
  for (const [dx, dy] of [[2, 0], [2, 1], [3, 0], [3, 1], [3, -1], [2, -2], [3, 2], [2, 2]] as const) {
    const warned = await post(s, t.leader, "/v1/alliance/hq", { x: hq.x + dx, y: hq.y + dy });
    if (warned.reason !== "buildings_will_be_lost") continue;
    expect(warned.buildings).toEqual(["field_hospital"]);
    const moved = await post(s, t.leader, "/v1/alliance/hq", { x: hq.x + dx, y: hq.y + dy, confirm: true });
    if (!moved.ok) continue;
    expect(moved.alliance.buildings.map((b: { building: string }) => b.building)).toEqual(["lantern_1"]);
    return;
  }
  throw new Error("no spot to move to");
}, LONG);

test("an alliance takes as many members as its level and its tents allow", async () => {
  const t = await team(s, 1);
  await points(t.allianceId, 20000);
  expect((await view(t.leader)).maxMembers).toBe(31);
  for (let i = 1; i < 31; i++) expect((await join(s, await player(s), t.allianceId)).ok, `member ${i}`).toBe(true);
  expect(await join(s, await player(s), t.allianceId)).toMatchObject({ ok: false, reason: "alliance_full" });
}, LONG);
