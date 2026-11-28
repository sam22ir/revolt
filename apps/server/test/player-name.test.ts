import { NAME_CHANGE_COOLDOWN_MS } from "@revolt/rules";
import { test } from "vitest";
import { call, connectChat, MANY_GUESTS, mine, player, post, say, team, type Player } from "./alliance-helpers.ts";
import { T0, type Json, type Server } from "./harness.ts";
import { getMap } from "./map-helpers.ts";
import { LONG, rows } from "./rows.ts";

const rename = (s: Server, p: Player, name: unknown): Promise<Json> => post(s, p, "/v1/account/name", { name });
const account = async (s: Server, p: Player): Promise<Json> => (await call(s, p, "GET", "/v1/state")).account;

test(
  "choosing a player name",
  async () => {
    await rows(MANY_GUESTS, {
      "a new guest has its random handle and may choose a name at once": async (s, ex) => {
        const a = await player(s);
        ex(await account(s, a)).toMatchObject({ handle: a.handle, nameChosen: false, nameChangeAt: 0 });
        const r = await rename(s, a, "  Amine  B ");
        ex(r).toMatchObject({ ok: true, now: T0, account: { handle: "Amine B", nameChosen: true, nameChangeAt: T0 + NAME_CHANGE_COOLDOWN_MS } });
        ex(await account(s, a), "state").toMatchObject({ handle: "Amine B", nameChosen: true });
      },
      "names are unique per server, ignoring case, accents and Arabic letter variants": async (s, ex) => {
        const [a, b] = [await player(s), await player(s)];
        ex(await rename(s, a, "José"), "first").toMatchObject({ ok: true });
        ex(await rename(s, b, "JOSE"), "case and accent").toMatchObject({ ok: false, reason: "name_taken" });
        ex(await rename(s, a.handle === b.handle ? a : b, "أمين"), "arabic").toMatchObject({ ok: true });
        const c = await player(s);
        ex(await rename(s, c, "امين"), "hamza").toMatchObject({ ok: false, reason: "name_taken" });
        // Another player's random handle is taken too, in any case.
        ex(await rename(s, c, c.handle === a.handle ? b.handle : (await player(s)).handle.toLowerCase()), "a handle").toMatchObject({ ok: false, reason: "name_taken" });
        ex((await account(s, c)).nameChosen, "unchanged").toBe(false);
      },
      "bad and blocked names are refused, and so are malformed bodies": async (s, ex) => {
        const a = await player(s);
        for (const n of ["ab", "x".repeat(13), "Ali😀", "bad‮name", 5, null]) ex(await rename(s, a, n), JSON.stringify(n)).toMatchObject({ ok: false, reason: "bad_name" });
        ex(await rename(s, a, "Admin"), "reserved").toMatchObject({ ok: false, reason: "name_blocked" });
        ex(await rename(s, a, "fuck_it"), "profanity").toMatchObject({ ok: false, reason: "name_blocked" });
        ex((await s.request("POST", "/v1/account/name", { token: a.token, raw: "[1]" })).status, "array body").toBe(400);
        ex((await s.request("POST", "/v1/account/name", { body: { name: "Amine" } })).status, "no session").toBe(401);
        ex((await account(s, a)).handle, "unchanged").toBe(a.handle);
      },
      "after the first choice, one change a week; the same name again is free": async (s, ex) => {
        const a = await player(s);
        await rename(s, a, "Amine");
        ex(await rename(s, a, "Amine"), "same name").toMatchObject({ ok: true, account: { handle: "Amine" } });
        s.now = T0 + NAME_CHANGE_COOLDOWN_MS - 1;
        ex(await rename(s, a, "Karim"), "too soon").toEqual({ ok: false, reason: "too_soon", nameChangeAt: T0 + NAME_CHANGE_COOLDOWN_MS, now: s.now });
        s.now = T0 + NAME_CHANGE_COOLDOWN_MS;
        ex(await rename(s, a, "Karim"), "a week later").toMatchObject({ ok: true, account: { handle: "Karim" } });
        // The old name is free again.
        const b = await player(s);
        ex(await rename(s, b, "amine"), "freed").toMatchObject({ ok: true });
      },
      "two renames at once: one wins, the other waits for the cooldown": async (s, ex) => {
        const a = await player(s);
        const rs = await Promise.all([rename(s, a, "First"), rename(s, a, "Second")]);
        ex(rs.filter((r) => r.ok)).toHaveLength(1);
        ex(rs.find((r) => !r.ok)).toMatchObject({ ok: false, reason: "too_soon" });
      },
      "the new name shows on the map, in the alliance, in its chat and on the leaderboard": async (s, ex) => {
        const t = await team(s, 2);
        const leader = t.leader;
        await getMap(s, leader.token);
        const socket = await connectChat(s, leader, t.allianceId);
        const other = await connectChat(s, t.members[0]!, t.allianceId);
        say(s, t.allianceId, socket, "before");
        ex(await rename(s, leader, "جميلة")).toMatchObject({ ok: true });
        const bases = (await getMap(s, leader.token)).bases;
        ex(bases.find((b) => b.mine)?.tag, "map").toBe("جميلة");
        ex((await mine(s, leader)).alliance?.members.find((m) => m.me)?.handle, "roster").toBe("جميلة");
        ex(other.received.some((m) => m.type === "members_changed"), "roster refresh pushed").toBe(true);
        say(s, t.allianceId, socket, "after");
        const handles = other.received.filter((m) => m.type === "chat").map((m) => m.message.handle);
        ex(handles, "chat").toEqual([leader.handle, "جميلة"]);
        const board = await call(s, leader, "GET", "/v1/leaderboard?board=power");
        ex(board.entries.map((e: { name: string }) => e.name), "leaderboard").toContain("جميلة");
        // Kicking by the new name works.
        ex(await post(s, leader, "/v1/alliance/kick", { handle: t.members[0]!.handle }), "kick by handle").toMatchObject({ ok: true });
      },
    });
  },
  LONG,
);
