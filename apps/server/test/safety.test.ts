import { REPORT_MUTE_MS, REPORTS_TO_MUTE } from "@revolt/rules";
import { afterEach, beforeEach, expect, test } from "vitest";
import { isMemberOf } from "../src/db/alliances.ts";
import { isMuted, pruneChatSafety } from "../src/db/chat-safety.ts";
import { recordStats } from "../src/db/stats.ts";
import { connectChat, MANY_GUESTS, mine, player, post, team, type Player } from "./alliance-helpers.ts";
import { DAY, HOUR, startServer, type Server } from "./harness.ts";
import { getMap, getState } from "./map-helpers.ts";
import { LONG } from "./rows.ts";

let s: Server;
beforeEach(async () => {
  s = await startServer(MANY_GUESTS);
});
afterEach(() => s.dispose());

const count = async (sql: string, ...b: unknown[]): Promise<number> => (await s.env.DB.prepare(sql).bind(...b).first<{ n: number }>())?.n ?? 0;

test("a player blocks another: their name comes with the alliance, until it is taken back", async () => {
  const t = await team(s, 2);
  const rude = t.members[0]!;
  expect(await post(s, t.leader, "/v1/chat/block", { handle: rude.handle, block: true })).toMatchObject({ ok: true, blocked: [rude.handle] });
  expect((await mine(s, t.leader) as never as { blocked: string[] }).blocked).toEqual([rude.handle]);
  expect((await mine(s, rude) as never as { blocked: string[] }).blocked, "the other is not told").toEqual([]);
  expect(await post(s, t.leader, "/v1/chat/block", { handle: rude.handle, block: false })).toMatchObject({ blocked: [] });
  expect(await post(s, t.leader, "/v1/chat/block", { handle: "NOBODY", block: true })).toMatchObject({ ok: false, reason: "target_not_found" });
  expect(await post(s, t.leader, "/v1/chat/block", { handle: t.leader.handle, block: true })).toMatchObject({ ok: false });
}, LONG);

test("enough different players reporting one silence them for a day; one player alone cannot", async () => {
  const t = await team(s, REPORTS_TO_MUTE + 1);
  const [rude, ...others] = t.members as [Player, ...Player[]];
  const socket = await connectChat(s, rude, t.allianceId);
  const room = s.room(t.allianceId).host;
  const say = (text: string) =>
    room.onFrameChecked(socket, JSON.stringify({ type: "chat", text }), s.now, async (id) => ((await isMuted(s.env.DB, id, s.now)) ? "muted" : isMemberOf(s.env.DB, id, t.allianceId)));
  await say("bad words");
  const id = room.message(1)?.id ?? 0;
  const report = (p: Player, message = id) => post(s, p, "/v1/chat/report", { id: message });
  expect(await report(t.leader)).toMatchObject({ ok: true, blocked: [rude.handle] });
  for (let i = 0; i < 4; i++) await report(t.leader);
  expect(await isMuted(s.env.DB, rude.id, s.now)).toBe(false);
  expect(await report(rude), "not one's own").toMatchObject({ ok: false, reason: "message_gone" });
  expect(await report(t.leader, 99)).toMatchObject({ ok: false, reason: "message_gone" });
  expect(await report(await player(s))).toMatchObject({ ok: false, reason: "not_member" });
  for (const p of others) await report(p);
  expect(await count("SELECT COUNT(*) AS n FROM chat_reports WHERE text = 'bad words'")).toBe(REPORTS_TO_MUTE);
  s.now += HOUR;
  await say("again");
  expect(socket.received.at(-1)).toEqual({ type: "error", reason: "muted" });
  expect(room.message(2)).toBeNull();
  s.now += REPORT_MUTE_MS;
  await say("sorry");
  expect(room.message(2)?.text).toBe("sorry");
  await pruneChatSafety(s.env.DB, s.now);
  expect(await count("SELECT COUNT(*) AS n FROM chat_mutes")).toBe(0);
}, LONG);

test("a deleted account is gone: its camp, its rows, its sessions; its alliance passes on", async () => {
  const t = await team(s, 2);
  await getMap(s, t.leader.token);
  await post(s, t.members[0]!, "/v1/chat/block", { handle: t.leader.handle, block: true });
  await s.env.DB.prepare("UPDATE accounts SET google_sub = 'g', google_email = 'a@b.c' WHERE id = ?").bind(t.leader.id).run();
  const remove = (body: unknown) => s.request("POST", "/v1/account/delete", { token: t.leader.token, body });
  expect((await remove({})).status, "asks to be sure").toBe(400);
  expect((await remove({ confirm: "delete" })).status).toBe(200);
  expect((await s.request("GET", "/v1/state", { token: t.leader.token })).status).toBe(401);
  for (const [table, column] of [["accounts", "id"], ["bases", "account_id"], ["sessions", "account_id"], ["alliance_members", "account_id"], ["chat_blocks", "blocked_id"]] as const)
    expect(await count(`SELECT COUNT(*) AS n FROM ${table} WHERE ${column} = ?`, t.leader.id), table).toBe(0);
  const heir = t.members[0]!;
  expect((await mine(s, heir)).alliance?.members).toMatchObject([{ handle: heir.handle, rank: "leader" }]);
  expect((await getMap(s, heir.token)).bases, "one camp left").toHaveLength(1);
  expect((await getState(s, heir.token)).levels.hq).toBeGreaterThanOrEqual(0);
}, LONG);

test("the last member's alliance ends with them", async () => {
  const t = await team(s, 1);
  await post(s, t.leader, "/v1/account/delete", { confirm: "delete" });
  expect(await count("SELECT COUNT(*) AS n FROM alliances")).toBe(0);
}, LONG);

test("the night's count: who came, who came back, where new players are", async () => {
  const early = await player(s);
  await player(s);
  s.now += DAY + HOUR;
  await getState(s, early.token);
  await player(s);
  const n = await recordStats(s.env.DB, s.now + HOUR);
  expect(n).toMatchObject({ new: 1, active: 2, from_1: 2, back_1: 1, from_7: 0, back_7: 0 });
  expect(Object.entries(n).filter(([k]) => k.startsWith("guide_")).reduce((sum, [, v]) => sum + v, 0)).toBe(1);
  await recordStats(s.env.DB, s.now + HOUR);
  expect(await count("SELECT n FROM stats_days WHERE name = 'back_1'")).toBe(1);
}, LONG);
