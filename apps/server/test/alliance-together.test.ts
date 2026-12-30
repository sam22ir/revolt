import {
  ALLIANCE_BUILDINGS,
  baseSiteOk,
  chestFor,
  CHESTS_PER_DAY,
  GIVE_ALLIANCE_POINTS,
  GIVE_POINTS,
  GIVES_PER_DAY,
  GUARD_STAY_MS,
  helpMs,
  sendLimit,
  ZERO_TROOPS,
  type MapSnapshot,
} from "@revolt/rules";
import { afterEach, beforeEach, describe, expect, test } from "vitest";
import { MANY_GUESTS, mine, player, post, team, type Player } from "./alliance-helpers.ts";
import { DAY, HOUR, MIN, startServer, type Json, type Server } from "./harness.ts";
import { editBase, getMap, getState, intent, nearestNpc } from "./map-helpers.ts";
import { body } from "./harness.ts";
import { LONG } from "./rows.ts";

let s: Server;
beforeEach(async () => {
  s = await startServer(MANY_GUESTS);
});
afterEach(() => s.dispose());

const equip = (p: Player, infantry = 500): Promise<void> =>
  editBase(s, p.id, (st) => {
    st.resources = { food: 5000, materiel: 5000, funds: 5000, support: 50, water: 0, fuel: 0 };
    st.troops.infantry = infantry;
  });
const home = async (p: Player): Promise<{ x: number; y: number }> => {
  const snap: MapSnapshot = await getMap(s, p.token);
  for (let y = 12; y < snap.size - 12; y += 3)
    for (let x = 12; x < snap.size - 12; x += 3) if (baseSiteOk(snap.terrainSeed, x, y) && (await post(s, p, "/v1/alliance/hq", { x, y })).ok === true) return { x, y };
  throw new Error("no home");
};
const points = (allianceId: string, n: number) =>
  s.env.DB.prepare("INSERT INTO alliance_treasury (alliance_id, donation_points) VALUES (?1, ?2) ON CONFLICT (alliance_id) DO UPDATE SET donation_points = ?2").bind(allianceId, n).run();
const count = async (sql: string, ...b: unknown[]): Promise<number> => (await s.env.DB.prepare(sql).bind(...b).first<{ n: number }>())?.n ?? 0;
/** A standing hospital, as one built before buildings had levels looks after the migration. */
const hospital = async (allianceId: string, at: { x: number; y: number }): Promise<void> => {
  await s.env.DB
    .prepare("INSERT INTO alliance_buildings (alliance_id, server, building, x, y, status, donated, workers, started_at, completed_at, level) VALUES (?, 'algeria-1', 'field_hospital', ?, ?, 'done', ?, 40, 0, 1, 1)")
    .bind(allianceId, at.x + 2, at.y, JSON.stringify(ALLIANCE_BUILDINGS.field_hospital.donation))
    .run();
};

describe("the alliance's buildings", () => {
  test("a standing hospital works for every member, is raised by the leader, and stops working for one who leaves", async () => {
    const t = await team(s, 2);
    const friend = t.members[0]!;
    await equip(t.leader);
    const hq = await home(t.leader);
    await hospital(t.allianceId, hq);
    for (const p of [t.leader, friend]) expect((await getState(s, p.token)).perks).toEqual({ heal_time: 0.2 });
    expect((await mine(s, friend)).alliance?.perks).toEqual({ heal_time: 0.2 });
    const raise = (p: Player) => post(s, p, "/v1/alliance/building/raise", { building: "field_hospital" });
    expect(await raise(friend)).toMatchObject({ ok: false, reason: "no_permission" });
    expect(await raise(t.leader)).toMatchObject({ ok: false, reason: "alliance_level" });
    await points(t.allianceId, 1000);
    const r = await raise(t.leader);
    expect((await getMap(s, (await player(s)).token)).hqs[0]?.level, "everyone sees the hall grow").toBe(2);
    expect(r.alliance.buildings[0]).toMatchObject({ status: "building", level: 1, donationNeed: { food: 600 }, workers: 0, workersNeed: 60, active: true });
    expect(await raise(t.leader)).toMatchObject({ ok: false, reason: "already_built" });
    expect((await getState(s, friend.token)).perks, "works on while it is raised").toEqual({ heal_time: 0.2 });
    await post(s, t.leader, "/v1/alliance/building/donate", { building: "field_hospital", offer: { food: 9999, materiel: 9999, funds: 9999 } });
    expect((await post(s, t.leader, "/v1/alliance/building/workers", { building: "field_hospital", count: 500 })).ok).toBe(true);
    s.now += HOUR;
    expect((await mine(s, friend)).alliance?.buildings?.[0]).toMatchObject({ status: "done", level: 2 });
    expect((await getState(s, friend.token)).perks).toEqual({ heal_time: 0.25 });
    expect((await getState(s, t.leader.token)).troops.infantry, "the workers are home").toBe(500);
    await post(s, friend, "/v1/alliance/leave");
    expect((await getState(s, friend.token)).perks).toEqual({});
  }, LONG);

  test("an intent uses what the alliance gives now, even if the camp was not read since", async () => {
    const t = await team(s, 1);
    await equip(t.leader);
    await hospital(t.allianceId, await home(t.leader));
    await editBase(s, t.leader.id, (st) => {
      delete st.perks;
      st.wounded.infantry = 10;
    });
    const r = await body(await intent(s, t.leader.token, { type: "heal" }));
    expect(r.state.perks).toEqual({ heal_time: 0.2 });
    const plain = await player(s);
    await equip(plain);
    await editBase(s, plain.id, (st) => void (st.wounded.infantry = 10));
    const q = await body(await intent(s, plain.token, { type: "heal" }));
    const took = (x: Json): number => x.state.healing.endsAt - x.state.healing.startedAt;
    expect(took(r)).toBe(Math.round(took(q) * 0.8));
  }, LONG);
});

describe("lessons", () => {
  test("every member gives a few times a day; the lesson then counts for all", async () => {
    const t = await team(s, 2);
    await equip(t.leader);
    const give = (p: Player, lesson = "swift_paths") => post(s, p, "/v1/alliance/give", { lesson });
    expect((await s.request("POST", "/v1/alliance/give", { token: t.leader.token, body: { lesson: "gold" } })).status).toBe(400);
    expect(await give(await player(s))).toMatchObject({ ok: false, reason: "not_member" });
    const first = await give(t.leader);
    expect(first.alliance).toMatchObject({ donationPoints: GIVE_ALLIANCE_POINTS, today: { gives: 1 }, lessons: { swift_paths: GIVE_POINTS, herb_gardens: 0 } });
    expect(first.state.resources.food).toBeLessThan(5000);
    for (let i = 1; i < GIVES_PER_DAY; i++) expect((await give(t.leader)).ok).toBe(true);
    expect(await give(t.leader)).toMatchObject({ ok: false, reason: "gives_done" });
    expect((await getState(s, t.members[0]!.token)).perks).toEqual({ march_speed: 0.03 });
    s.now += DAY;
    expect((await give(t.leader, "herb_gardens")).alliance.today).toMatchObject({ gives: 1, sent: 0, chests: 0 });
    await s.env.DB.prepare("UPDATE alliance_lessons SET points = 18000").run();
    expect(await give(t.leader)).toMatchObject({ ok: false, reason: "lesson_done" });
    await editBase(s, t.leader.id, (st) => void (st.resources.food = 1));
    expect(await give(t.leader, "full_packs")).toMatchObject({ ok: false, reason: "insufficient" });
    expect(await count("SELECT COUNT(*) AS n FROM batch_assert")).toBe(0);
  }, LONG);

  test("two gives at the same moment both count, and the day's limit holds", async () => {
    const t = await team(s, 1);
    await equip(t.leader);
    const all = await Promise.allSettled(Array.from({ length: 8 }, () => post(s, t.leader, "/v1/alliance/give", { lesson: "full_packs" })));
    const done = all.filter((r) => r.status === "fulfilled" && r.value.ok).length;
    expect(done).toBeLessThanOrEqual(GIVES_PER_DAY);
    expect(await count("SELECT points AS n FROM alliance_lessons")).toBe(done * GIVE_POINTS);
    expect(await count("SELECT gives AS n FROM alliance_days")).toBe(done);
  }, LONG);
});

describe("things sent", () => {
  test("a parcel of resources is paid, waits with the friend's gifts, and keeps to the day's limit", async () => {
    const t = await team(s, 2);
    const friend = t.members[0]!;
    await equip(t.leader);
    const send = (offer: object, handle = friend.handle, by = t.leader) => post(s, by, "/v1/alliance/send", { handle, offer });
    const r = await send({ food: 200, funds: 50 });
    expect(r).toMatchObject({ ok: true, alliance: { today: { sent: 250 } }, state: { resources: { food: 4800, funds: 4950 } } });
    const got = await getState(s, friend.token);
    expect(got.gifts.parcels.at(-1)).toMatchObject({ from: "member", who: t.leader.handle, reward: { resources: { food: 200, funds: 50 } } });
    expect(await send({ food: 10 }, t.leader.handle)).toMatchObject({ ok: false, reason: "own_camp" });
    expect(await send({ food: 10 }, "NOBODY")).toMatchObject({ ok: false, reason: "target_not_found" });
    expect(await send({ food: 0 })).toMatchObject({ ok: false, reason: "nothing_offered" });
    expect(await send({ food: sendLimit((await getState(s, t.leader.token)).levels.hq) })).toMatchObject({ ok: false, reason: "send_limit" });
    const stranger = await player(s);
    expect(await send({ food: 10 }, friend.handle, stranger)).toMatchObject({ ok: false, reason: "not_member" });
    expect(s.room(t.allianceId).notices).toContain("help_changed");
  }, LONG);

  test("fighters lent stand in the friend's camp and come home", async () => {
    const t = await team(s, 2);
    const friend = t.members[0]!;
    await equip(t.leader, 100);
    const guard = (n: number) => post(s, t.leader, "/v1/alliance/guard", { handle: friend.handle, troops: { infantry: n } });
    expect(await guard(40), "a friend who never looked at the map has no camp yet").toMatchObject({ ok: false, reason: "no_camp" });
    await getMap(s, friend.token);
    expect(await guard(400)).toMatchObject({ ok: false, reason: "not_enough_troops" });
    const r = await guard(40);
    expect(r.state.troops.infantry).toBe(60);
    const m = r.state.marches[0];
    expect(m).toMatchObject({ guard: { handle: friend.handle }, troops: { infantry: 40 } });
    expect((await getState(s, friend.token)).guards).toEqual([{ id: m.id, handle: t.leader.handle, troops: { ...ZERO_TROOPS, infantry: 40 }, from: m.arriveAt, until: m.arriveAt + GUARD_STAY_MS }]);
    s.now = m.returnAt;
    expect((await getState(s, t.leader.token)).troops.infantry).toBe(100);
  }, LONG);
});

describe("chests", () => {
  const chest = (allianceId: string, id: string, at: number, kind = "rally", level = 6) =>
    s.env.DB.prepare("INSERT INTO alliance_chests (id, alliance_id, kind, level, handle, at) VALUES (?, ?, ?, ?, 'OMAR', ?)").bind(id, allianceId, kind, level, at).run();

  test("one member's win leaves a chest for each, opened once, within the day's limit", async () => {
    const t = await team(s, 2);
    const friend = t.members[0]!;
    await editBase(s, t.leader.id, (st) => void (st.troops.infantry = 9000));
    const target = nearestNpc(await getMap(s, t.leader.token), 5);
    const sent = await body(await intent(s, t.leader.token, { type: "march", target: target.id, troops: { infantry: 8000 } }));
    s.now = sent.state.marches[0].arriveAt;
    await s.fireAlarm();
    const seen = (await mine(s, friend)).alliance?.chests ?? [];
    expect(seen).toMatchObject([{ kind: "post", level: 5, handle: t.leader.handle }]);
    const before = (await getState(s, friend.token)).items?.any_5 ?? 0;
    const r = await post(s, friend, "/v1/alliance/chests");
    expect(r).toMatchObject({ ok: true, rewards: [chestFor("post", 5)], alliance: { chests: [], today: { chests: 1 } } });
    expect(r.state.items.any_5).toBe(before + 1);
    expect(await post(s, friend, "/v1/alliance/chests")).toMatchObject({ ok: false, reason: "chest_gone" });
    expect((await mine(s, t.leader)).alliance?.chests, "the winner's own is still there").toHaveLength(1);
    const late = await player(s);
    s.now += MIN;
    await post(s, late, "/v1/alliance/join", { id: t.allianceId });
    expect((await mine(s, late)).alliance?.chests, "nothing from before they joined").toEqual([]);
    for (let i = 0; i < CHESTS_PER_DAY + 2; i++) await chest(t.allianceId, `c${i}`, s.now);
    expect((await post(s, friend, "/v1/alliance/chests")).rewards).toHaveLength(CHESTS_PER_DAY - 1);
    expect(await post(s, friend, "/v1/alliance/chests")).toMatchObject({ ok: false, reason: "chests_done" });
    s.now += 2 * DAY;
    expect((await mine(s, friend)).alliance?.chests, "not kept for ever").toEqual([]);
  }, LONG);
});

describe("help", () => {
  const heal = (p: Player, ms: number) =>
    editBase(s, p.id, (st) => {
      st.healing = { troops: { ...ZERO_TROOPS, infantry: 5 }, startedAt: s.now, endsAt: s.now + ms };
    });
  test("the infirmary can be helped, a long job by more, and one press helps everyone", async () => {
    const t = await team(s, 8);
    const [me, ...others] = [t.leader, ...t.members];
    for (const p of others) {
      await heal(p, 10 * HOUR);
      expect((await post(s, p, "/v1/help/request", { kind: "healing" })).ok).toBe(true);
    }
    const first = await post(s, me!, "/v1/help/all");
    expect(first).toMatchObject({ ok: true, helped: 5, left: 2 });
    expect(await post(s, me!, "/v1/help/all")).toMatchObject({ ok: true, helped: 2, left: 0 });
    expect(await post(s, me!, "/v1/help/all")).toMatchObject({ ok: false, reason: "no_help_open" });
    const job = { startedAt: s.now, endsAt: s.now + 10 * HOUR };
    for (const p of others) expect((await getState(s, p.token)).healing.endsAt).toBe(job.endsAt - helpMs(job));
    expect(await count("SELECT COUNT(*) AS n FROM batch_assert")).toBe(0);
  }, LONG);

  test("computer-run camps keep a small alliance company: listed apart, and quick to help", async () => {
    s.neighbours = true;
    const t = await team(s, 2);
    await getMap(s, t.leader.token);
    const seen = (await mine(s, t.leader)).alliance!;
    expect(seen.members).toHaveLength(2);
    expect(seen.companions).toHaveLength(3);
    await heal(t.leader, 10 * HOUR);
    const r = await post(s, t.leader, "/v1/help/request", { kind: "healing" });
    expect(r.request.helps).toBe(3);
    expect(r.state.healing.endsAt).toBe(r.request.endsAt);
    expect(r.request.endsAt).toBeLessThan(s.now + 10 * HOUR - 29 * MIN);
    expect((await mine(s, t.members[0]!)).help[0]).toMatchObject({ helps: 3, helped: false });
    // They march with the alliance's rally too.
    await editBase(s, t.leader.id, (st) => void (st.troops.infantry = 500));
    const target = nearestNpc(await getMap(s, t.leader.token), 3);
    const rally = await body(await intent(s, t.leader.token, { type: "rally_start", target: target.id, troops: { infantry: 300 }, gather: 60_000 }));
    expect(rally.ok).toBe(true);
    expect((await getMap(s, t.leader.token)).rallies[0]?.friends?.camps).toBeGreaterThan(0);
  }, LONG);
});

test("an alliance that ends leaves nothing behind, and the daily job drops old days", async () => {
  const t = await team(s, 1);
  await equip(t.leader);
  await post(s, t.leader, "/v1/alliance/give", { lesson: "full_packs" });
  await s.env.DB.prepare("INSERT INTO alliance_chests (id, alliance_id, kind, level, handle, at) VALUES ('x', ?, 'post', 5, 'A', ?)").bind(t.allianceId, s.now).run();
  await post(s, t.leader, "/v1/alliance/chests");
  await post(s, t.leader, "/v1/alliance/leave");
  for (const table of ["alliance_lessons", "alliance_chests", "alliance_chests_opened"]) expect(await count(`SELECT COUNT(*) AS n FROM ${table}`), table).toBe(0);
});
