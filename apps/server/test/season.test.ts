import { CAPITAL_LEAST, DAY_MS, fortKey, missionDay, missionWeek, season, type MapSnapshot } from "@revolt/rules";
import { afterEach, beforeEach, expect, test } from "vitest";
import { create, join, MANY_GUESTS, player, post, type Player } from "./alliance-helpers.ts";
import { body, HOUR, startServer, type Json, type Server } from "./harness.ts";
import { editBase, getMap, getState } from "./map-helpers.ts";
import { LONG } from "./rows.ts";

let s: Server;
beforeEach(async () => {
  s = await startServer(MANY_GUESTS);
});
afterEach(() => s.dispose());

const get = async (p: Player, path: string): Promise<Json> => body(await s.request("GET", path, { token: p.token }));
const troops = (infantry: number) => ({ infantry, scout: 0, saboteur: 0, sniper: 0, tank: 0, truck: 0 });
const arm = (p: Player, infantry = 400): Promise<void> =>
  editBase(s, p.id, (st) => {
    st.troops.infantry = infantry;
    st.resources = { food: 100, materiel: 100, funds: 100, support: 0, water: 0, fuel: 0 };
  });
const strike = (p: Player, infantry = 400) => post(s, p, "/v1/season/assault", { troops: troops(infantry), tactic: "assault" });
const award = (p: Player, key: string, points: number, at: number, server = "algeria-1") =>
  s.env.DB.prepare("INSERT INTO live_awards (march_id, key, account_id, server, points, at) VALUES (?, ?, ?, ?, ?, ?)").bind(`${p.id}${key}${at}`, key, p.id, server, points, at).run();

test("before the first season there is only the date; the capital opens after five weeks", async () => {
  s.now = season(0).startsAt - HOUR;
  const p = await player(s);
  await arm(p);
  expect(await get(p, "/v1/season")).toEqual({ phase: "before", index: 0, startsAt: season(0).startsAt, now: s.now, past: [] });
  expect(await strike(p)).toMatchObject({ ok: false, reason: "not_open" });
  s.now = season(0).startsAt + HOUR;
  expect(await get(p, "/v1/season")).toMatchObject({ phase: "regions", walls: CAPITAL_LEAST, damage: 0, points: 0, step: -1, claim: null });
  expect(await strike(p)).toMatchObject({ ok: false, reason: "not_open" });
});

test("everyone attacks one capital until it falls; the names stay and the reward is paid once", async () => {
  s.now = season(0).capitalAt + HOUR;
  const a = await player(s);
  const b = await player(s);
  await create(s, a);
  await award(a, "season:0", 320, season(0).startsAt + DAY_MS);
  let last: Json = {};
  let blows = 0;
  while (last.fell !== true) {
    for (const p of [a, b]) {
      await arm(p);
      last = await strike(p);
      expect(last).toMatchObject({ ok: true, damage: expect.any(Number) });
      blows += 1;
      if (last.fell) break;
      expect(await strike(p)).toMatchObject({ ok: false, reason: "resting" });
    }
    s.now += 4 * HOUR;
  }
  expect(blows).toBeGreaterThan(10);
  const v = await get(a, "/v1/season");
  expect(v).toMatchObject({ phase: "free", damage: v.walls, fall: { name: expect.any(String) }, claim: null });
  expect(v.leaders.filter((x: Json) => x.board === "players")).toHaveLength(2);
  await arm(a);
  expect(await strike(a)).toMatchObject({ ok: false, reason: "not_open" });
  expect(await post(s, a, "/v1/season/claim")).toMatchObject({ ok: false, reason: "no_reward" });

  s.now = season(0).closesAt + HOUR;
  const done = await get(a, "/v1/season");
  expect(done.claim).toMatchObject({ season: 0, reward: { shards: expect.any(Number) } });
  expect(done.past).toEqual([{ season: 0, fall: v.fall, names: expect.arrayContaining([expect.objectContaining({ board: "alliances", rank: 1 })]) }]);
  const paid = await post(s, a, "/v1/season/claim");
  expect(paid).toMatchObject({ ok: true, reward: done.claim.reward });
  expect(await post(s, a, "/v1/season/claim")).toMatchObject({ ok: false });
  // The names outlive the season, and the one who left.
  s.now = season(1).startsAt + DAY_MS;
  expect(await get(b, "/v1/season")).toMatchObject({ phase: "regions", index: 1, damage: 0, claim: { season: 0 }, past: done.past });
}, LONG);

test("a new season finds the country occupied again", async () => {
  s.now = season(0).endsAt - DAY_MS;
  const p = await player(s);
  await getMap(s, p.token);
  s.map("algeria-1").sql.exec("INSERT INTO liberations (region, alliance_id, from_at, until_at, held_until) VALUES (3, NULL, ?, NULL, ?)", s.now, s.now + 4 * DAY_MS);
  expect(((await getMap(s, p.token)) as MapSnapshot).liberations.filter((l) => l.until === null)).toHaveLength(1);
  s.now = season(1).startsAt + 1000;
  expect(((await getMap(s, p.token)) as MapSnapshot).liberations.filter((l) => l.until === null)).toHaveLength(0);
});

test("the alliances race for the week: ten members count, and last week's prize is paid once", async () => {
  s.now = season(0).startsAt + 10 * DAY_MS;
  const a = await player(s);
  const c = await player(s);
  const d = await player(s);
  const one = await create(s, a);
  expect((await join(s, d, one.alliance.id)).ok).toBe(true);
  const two = await create(s, c, "Second", "SND");
  const outsider = await player(s);
  expect(await get(outsider, "/v1/alliance/contest")).toMatchObject({ contest: null });
  const week = missionWeek(missionDay(s.now, "algeria"));
  await award(a, fortKey(week, one.alliance.id), 350, s.now);
  // Members in another land count for the same alliance.
  await award(c, fortKey(week, two.alliance.id), 500, s.now, "island-1");
  const { contest } = await get(a, "/v1/alliance/contest");
  expect(contest.rows.map((r: Json) => [r.rank, r.points, r.mine])).toEqual([[1, 500, false], [2, 350, true]]);
  expect(contest.last).toBeNull();
  s.now = contest.endsAt + HOUR;
  expect((await get(a, "/v1/alliance/contest")).contest).toMatchObject({ rows: [], last: { rank: 2, points: 350, waits: true } });
  expect((await get(d, "/v1/alliance/contest")).contest.last.waits).toBe(false);
  expect(await post(s, d, "/v1/alliance/contest/claim")).toMatchObject({ ok: false, reason: "no_part_in_it" });
  expect(await post(s, a, "/v1/alliance/contest/claim")).toMatchObject({ ok: true, reward: { shards: 6 } });
  expect(await post(s, a, "/v1/alliance/contest/claim")).toMatchObject({ ok: false, reason: "already_claimed" });
}, LONG);

test("equipment is worn, taken off and sewn through intents", async () => {
  const p = await player(s);
  await editBase(s, p.id, (st) => {
    (st as { heroes: unknown }).heroes = { owned: { dock_foreman: { level: 1, shards: 0 }, mountain_guide: { level: 1, shards: 0 } }, pity: 0, gear: { chest: { cloak_1: 4 }, worn: {} } };
  });
  const hero = Object.keys((await getState(s, p.token)).heroes.owned)[0]!;
  const act = (b: object) => post(s, p, "/v1/intent", b);
  expect(await act({ type: "gear_merge", piece: "cloak_1" })).toMatchObject({ ok: true, state: { heroes: { gear: { chest: { cloak_1: 1, cloak_2: 1 } } } } });
  expect(await act({ type: "gear_wear", hero, piece: "cloak_2" })).toMatchObject({ ok: true, state: { heroes: { gear: { worn: { [hero]: { cloak: 2 } } } } } });
  expect(await act({ type: "gear_off", hero, slot: "cloak" })).toMatchObject({ ok: true });
  expect(await act({ type: "gear_off", hero, slot: "cloak" })).toMatchObject({ ok: false, reason: "nothing_worn" });
  expect((await s.request("POST", "/v1/intent", { token: p.token, body: { type: "gear_wear", hero, piece: "hat_1" } })).status).toBe(400);
});
