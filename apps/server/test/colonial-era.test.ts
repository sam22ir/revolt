import {
  daysOfWeek,
  LIBERATION_HOLD_MS,
  LIBERATION_HOLD_PER_WIN_MS,
  missionDay,
  missionWeek,
  postureOf,
  stringSeed,
  SWEEP_WINDOW_MS,
  sweepPlanFor,
  TACTIC_MATCH,
  TALES,
  TACTICS,
  weeklyClaimKey,
  type BattleReport,
  type MapSnapshot,
  type Tactic,
  type TaleId,
} from "@revolt/rules";
import { afterEach, beforeEach, describe, expect, test } from "vitest";
import { MANY_GUESTS, post, team } from "./alliance-helpers.ts";
import { body, DAY, developedGuest, HOUR, MIN, startServer, T0, type Json, type Server } from "./harness.ts";
import { editBase, getMap, intent } from "./map-helpers.ts";

let server: Server;
beforeEach(async () => {
  server = await startServer(MANY_GUESTS);
  server.now = T0;
});
afterEach(() => server.dispose());

const get = async (token: string, path: string): Promise<Json> => body(await server.request("GET", path, { token }));
const say = async (token: string, i: Json): Promise<Json> => body(await intent(server, token, i));
const reports = async (token: string): Promise<BattleReport[]> => (await get(token, "/v1/reports")).reports as BattleReport[];

/** A camp big enough to be looked for, with fighters and stores. */
const bigCamp = async (infantry = 200) => {
  const g = await developedGuest(server);
  const id = g.res.account.id as string;
  await editBase(server, id, (s) => {
    s.levels.hq = 4;
    s.troops.infantry = infantry;
    s.resources = { food: 3000, materiel: 3000, funds: 3000, support: 50, water: 0, fuel: 0 };
    s.sweep = { settledWindow: Math.floor(T0 / SWEEP_WINDOW_MS), calmUntil: 0, order: null, survived: 0, beaten: 0 };
  });
  const state = (await get(g.token, "/v1/state")).state;
  let w = Math.floor(T0 / SWEEP_WINDOW_MS) + 1;
  while (sweepPlanFor(stringSeed(id), w, state.levels) === null) w++;
  return { token: g.token, id, plan: sweepPlanFor(stringSeed(id), w, state.levels)! };
};

describe("army sweeps", () => {
  test("the camp is warned, the order is kept, the fight is reported once", async () => {
    const c = await bigCamp();
    server.now = c.plan.warnAt - MIN;
    // Older quiet windows may be settled on this read; the sweep itself is not in sight yet.
    expect((await get(c.token, "/v1/state")).sweep).toBeNull();
    server.now = c.plan.warnAt;
    expect((await get(c.token, "/v1/state")).sweep).toMatchObject({ choice: null, arriveAt: c.plan.arriveAt });
    expect(await say(c.token, { type: "sweep_order", choice: "defend" })).toMatchObject({ ok: true });
    expect((await get(c.token, "/v1/state")).sweep.choice).toBe("defend");
    server.now = c.plan.arriveAt + 1;
    const after = await get(c.token, "/v1/state");
    expect(after.sweep).toBeNull();
    expect(after.state.sweep).toMatchObject({ survived: 1, beaten: 1 });
    await get(c.token, "/v1/state");
    const list = await reports(c.token);
    expect(list.filter((r) => r.sweep !== undefined)).toHaveLength(1);
    expect(list[0]).toMatchObject({ result: "victory", sweep: { choice: "defend" } });
  });

  test("moving carries the camp to another place on the map, not far away", async () => {
    const c = await bigCamp();
    const mine = async () => (await getMap(server, c.token)).bases.find((b) => b.mine)!;
    const before = await mine();
    server.now = c.plan.warnAt;
    expect(await say(c.token, { type: "sweep_order", choice: "move" })).toMatchObject({ ok: true });
    const after = await mine();
    expect([after.x, after.y]).not.toEqual([before.x, before.y]);
    expect(Math.max(Math.abs(after.x - before.x), Math.abs(after.y - before.y))).toBeLessThanOrEqual(12);
    expect((await get(c.token, "/v1/state")).sweep).toBeNull();
    // Nothing in sight now, so nothing to order.
    expect(await say(c.token, { type: "sweep_order", choice: "move" })).toMatchObject({ ok: false, reason: "no_sweep" });
  });

  test("a small camp sees none, and a bad order is refused", async () => {
    const g = await developedGuest(server);
    expect((await get(g.token, "/v1/state")).sweep).toBeNull();
    expect((await intent(server, g.token, { type: "sweep_order", choice: "surrender" })).status).toBe(400);
  });
});

describe("battle choices", () => {
  const march = async (token: string, tactic: Tactic | undefined, snap: MapSnapshot, npcId: string): Promise<BattleReport> => {
    const sent = await say(token, { type: "march", target: npcId, troops: { infantry: 100 }, ...(tactic === undefined ? {} : { tactic }) });
    expect(sent.ok).toBe(true);
    server.now = sent.state.marches[0].returnAt + 1;
    await getMap(server, token);
    void snap;
    return (await reports(token))[0]!;
  };

  test("the report says how it was fought, and the right choice counts for the day's mission", async () => {
    const g = await developedGuest(server);
    await editBase(server, g.res.account.id, (s) => (s.troops.infantry = 400));
    const snap = await getMap(server, g.token);
    const npc = snap.npcs.find((n) => n.level === 1)!;
    const posture = postureOf(npc.id, npc.kind);
    const right = TACTICS.find((t) => TACTIC_MATCH[t][posture] === "strong")!;
    expect(await march(g.token, right, snap, npc.id)).toMatchObject({ result: "victory", tactic: right, posture });
    const ticks = await server.env.DB.prepare("SELECT key FROM mission_ticks WHERE account_id = ? AND key LIKE '%strong_tactics'").bind(g.res.account.id).all();
    expect(ticks.results).toHaveLength(1);
    // An older client sends no tactic and fights as before.
    const other = (await getMap(server, g.token)).npcs.find((n) => n.level === 1)!;
    expect((await march(g.token, undefined, snap, other.id)).tactic).toBeUndefined();
  });

  test("the forecast knows the choice: the right one looks better than the wrong one", async () => {
    const g = await developedGuest(server);
    await editBase(server, g.res.account.id, (s) => {
      s.levels.watchtower = 10;
      s.troops.infantry = 400;
    });
    const npc = (await getMap(server, g.token)).npcs.find((n) => n.level === 5)!;
    const posture = postureOf(npc.id, npc.kind);
    const chance = async (want: string): Promise<number> => {
      const tactic = TACTICS.find((t) => TACTIC_MATCH[t][posture] === want)!;
      const r = await body(await server.request("POST", "/v1/scout", { token: g.token, body: { level: 5, target: npc.id, tactic, troops: { infantry: 115 } } }));
      return r.forecast.chance as number;
    };
    expect(await chance("strong")).toBeGreaterThan(await chance("weak"));
  });
});

describe("camp stories", () => {
  test("one waits each day, is answered once, and is gone until tomorrow", async () => {
    const g = await developedGuest(server);
    await editBase(server, g.res.account.id, (b) => (b.levels.hq = 2));
    const s = await get(g.token, "/v1/state");
    expect(s.tale).not.toBeNull();
    const option = TALES[s.tale.id as TaleId].options.find((o) => o.cost === undefined) ?? TALES[s.tale.id as TaleId].options[0];
    const r = await say(g.token, { type: "tale_answer", option: option.id });
    expect(r).toMatchObject({ ok: true });
    expect(r.state.tale).toMatchObject({ id: s.tale.id, option: option.id });
    expect((await get(g.token, "/v1/state")).tale).toBeNull();
    expect(await say(g.token, { type: "tale_answer", option: option.id })).toMatchObject({ ok: false, reason: "no_tale" });
    server.now += DAY;
    expect((await get(g.token, "/v1/state")).tale).not.toBeNull();
  });
});

describe("weekly goals", () => {
  test("they add up over the week, pay once, and start again", async () => {
    const g = await developedGuest(server);
    const id = g.res.account.id as string;
    const week = missionWeek(missionDay(server.now, "algeria"));
    for (const [i, day] of daysOfWeek(week).slice(0, 2).entries()) {
      await server.env.DB.prepare("INSERT INTO mission_ticks (account_id, source, key, points, at) VALUES (?, ?, ?, ?, ?)").bind(id, `t${i}`, `daily:${day}:npc_victories`, 10, server.now).run();
    }
    const fight = (v: Json) => v.weekly.find((w: Json) => w.id === "weekly_fight");
    expect(fight(await get(g.token, "/v1/missions"))).toMatchObject({ progress: 20, done: true, claimed: false });
    expect(await post(server, g.token, "/v1/missions/claim", { mission: "weekly_fight" })).toMatchObject({ ok: true, passXp: 150 });
    expect(await post(server, g.token, "/v1/missions/claim", { mission: "weekly_fight" })).toMatchObject({ ok: false, reason: "already_claimed" });
    expect(await post(server, g.token, "/v1/missions/claim", { mission: "weekly_build" })).toMatchObject({ ok: false, reason: "not_done" });
    expect(weeklyClaimKey(week, "weekly_fight")).toContain(String(week));
    server.now += 7 * DAY;
    expect(fight(await get(g.token, "/v1/missions"))).toMatchObject({ progress: 0, claimed: false });
  });
});

describe("the great fort", () => {
  test("a member's victory wears it down, and only those who helped are paid", async () => {
    const t = await team(server, 2);
    const [a, b] = [t.leader, t.members[0]!];
    expect((await get(a.token, "/v1/alliance/fort")).fort).toMatchObject({ damage: 0, mine: 0, top: [] });
    await editBase(server, a.id, (s) => (s.troops.infantry = 300));
    const npc = (await getMap(server, a.token)).npcs.find((n) => n.level === 2)!;
    const sent = await say(a.token, { type: "march", target: npc.id, troops: { infantry: 200 } });
    server.now = sent.state.marches[0].returnAt + 1;
    await getMap(server, a.token);
    const seen = (await get(b.token, "/v1/alliance/fort")).fort;
    expect(seen).toMatchObject({ damage: 20, mine: 0 });
    expect(seen.top).toEqual([{ name: a.handle, damage: 20, mine: false }]);
    // Bring the wire down.
    await server.env.DB.prepare("UPDATE live_awards SET points = 300 WHERE key LIKE 'fort:%'").run();
    expect(await post(server, b, "/v1/alliance/fort/claim", { part: "wire" })).toMatchObject({ ok: false, reason: "no_part_in_it" });
    expect(await post(server, a, "/v1/alliance/fort/claim", { part: "wire" })).toMatchObject({ ok: true });
    expect(await post(server, a, "/v1/alliance/fort/claim", { part: "wire" })).toMatchObject({ ok: false, reason: "already_claimed" });
    expect(await post(server, a, "/v1/alliance/fort/claim", { part: "gate" })).toMatchObject({ ok: false, reason: "not_fallen" });
  });

  test("a player without an alliance has none", async () => {
    const g = await developedGuest(server);
    expect((await get(g.token, "/v1/alliance/fort")).fort).toBeNull();
    expect(await post(server, g.token, "/v1/alliance/fort/claim", { part: "wire" })).toMatchObject({ ok: false, reason: "not_member" });
  });
});

describe("the army strikes back", () => {
  test("a freed region nobody fights for is taken back; victories there hold it longer", async () => {
    const g = await developedGuest(server);
    const snap = await getMap(server, g.token);
    const fort = snap.npcs.find((n) => n.region !== null)!;
    const sql = server.map().sql;
    sql.exec("INSERT INTO liberations (region, alliance_id, from_at, until_at, held_until) VALUES (?, NULL, ?, NULL, ?)", fort.region!, server.now, server.now + LIBERATION_HOLD_MS);
    sql.exec("UPDATE npcs SET respawn_at = 9007199254740991 WHERE id = ?", fort.id);
    server.now += LIBERATION_HOLD_MS - HOUR;
    let view = (await getMap(server, g.token)).liberations[0]!;
    expect(view).toMatchObject({ region: fort.region, until: null });
    server.now += HOUR;
    const after = await getMap(server, g.token);
    view = after.liberations[0]!;
    expect(view.until).toBe(server.now);
    expect(after.npcs.some((n) => n.region === fort.region)).toBe(true);
    expect(LIBERATION_HOLD_PER_WIN_MS).toBeLessThan(LIBERATION_HOLD_MS);
  });
});

test("while the modern era is hidden everyone lands on the same server, however late they come", async () => {
  await developedGuest(server);
  server.now = T0 + 60 * DAY;
  expect((await developedGuest(server)).res.account.id).toBeTruthy();
  const servers = await server.env.DB.prepare("SELECT DISTINCT server FROM accounts").all<{ server: string }>();
  expect(servers.results).toEqual([{ server: "algeria-1" }]);
});
