import { ERA_TRANSITION_MS } from "@revolt/rules";
import { afterEach, beforeEach, describe, expect, test } from "vitest";
import { create, join, player as allianceMember } from "./alliance-helpers.ts";
import { startServer, T0, type Server } from "./harness.ts";
import { fighter, get, sql } from "./live-helpers.ts";

let server: Server;
beforeEach(async () => {
  server = await startServer({ GUEST_LIMIT_PER_HOUR: "100000", MODERN_ERA: "1" });
});
afterEach(() => server.dispose());

const rival = async (handle: string, power: number, regions = 0, reached = T0): Promise<string> => {
  const id = `rival-${handle}`;
  await server.env.DB.prepare("INSERT INTO accounts (id, created_at, handle, server) VALUES (?, ?, ?, 'algeria-1')").bind(id, T0, handle).run();
  await server.env.DB.prepare("INSERT INTO score_snapshots (account_id, server, power, regions, updated_at) VALUES (?, 'algeria-1', ?, ?, ?)").bind(id, power, regions, reached).run();
  return id;
};

describe("rows carry their card", () => {
  test("a player row has power, regions and the alliance name; the badge is 0 without one", async () => {
    const leader = await allianceMember(server);
    await create(server, leader, "Free Lands", "FL");
    const b = await get(server, leader.token, "/v1/leaderboard?board=power");
    const mine = b.entries.find((e: { mine: boolean }) => e.mine);
    expect(mine.badge).toBe(0);
    expect(mine.card).toMatchObject({ kind: "player", alliance: "Free Lands" });
  });

  test("territory board ranks zones above buildings, skips alliances with none, and lists members and HQ-less cards", async () => {
    const a = await allianceMember(server);
    const made = await create(server, a, "Alpha Wing", "AW");
    const other = await allianceMember(server);
    const second = await create(server, other, "Beta Wing", "BW");
    await join(server, await allianceMember(server), made.alliance.id);
    await server.env.DB.prepare("INSERT INTO alliance_zones (server, region, alliance_id, x, y, captured_at) VALUES ('algeria-1', 1, ?, 5, 5, ?)").bind(made.alliance.id, T0).run();
    await server.env.DB
      .prepare("INSERT INTO alliance_buildings (alliance_id, server, building, x, y, status, donated, started_at, completed_at) VALUES (?, 'algeria-1', 'field_hospital', 9, 9, 'done', '{}', ?, ?)")
      .bind(second.alliance.id, T0, T0)
      .run();
    const b = await get(server, a.token, "/v1/leaderboard?board=territory");
    expect(b.entries.map((e: { name: string; score: number }) => [e.name, e.score])).toEqual([["Alpha Wing", 3], ["Beta Wing", 1]]);
    expect(b.entries[0].card).toMatchObject({ kind: "alliance", zones: 1, buildings: 0, members: 2, territory: 3 });
    expect(b.entries[0].mine).toBe(true);
    expect(b.me.rank).toBe(1);
  });
});

describe("Hall of Heroes", () => {
  test("stays closed in the colonial era", async () => {
    const f = await fighter(server);
    const h = await get(server, f.token, "/v1/hall");
    expect(h).toMatchObject({ open: false, boards: {}, myBadges: [] });
    expect(await sql(server, "SELECT * FROM hall_runs")).toHaveLength(0);
  });

  test("freezes the podium once the era turns, awards badges to the top three players, and never changes after", async () => {
    const f = await fighter(server);
    await get(server, f.token, "/v1/state");
    await rival("AAAAAA", 900_000_000, 7);
    await rival("BBBBBB", 800_000_000, 6);
    await rival("CCCCCC", 700_000_000, 5);
    const late = await rival("DDDDDD", 600_000_000, 4);
    server.now += ERA_TRANSITION_MS + 1000;
    const h = await get(server, f.token, "/v1/hall");
    expect(h.open).toBe(true);
    expect(h.boards.power.map((e: { name: string }) => e.name)).toEqual(["AAAAAA", "BBBBBB", "CCCCCC"]);
    expect(h.boards.regions.map((e: { rank: number }) => e.rank)).toEqual([1, 2, 3]);
    const badges = await sql<{ account_id: string; rank: number }>(server, "SELECT account_id, rank FROM badges WHERE board = 'power' ORDER BY rank");
    expect(badges.map((b) => b.account_id)).toEqual(["rival-AAAAAA", "rival-BBBBBB", "rival-CCCCCC"]);
    // A later change does not rewrite the record.
    await server.env.DB.prepare("UPDATE score_snapshots SET power = 999999999999 WHERE account_id = ?").bind(late).run();
    const again = await get(server, f.token, "/v1/hall");
    expect(again.boards.power.map((e: { name: string }) => e.name)).toEqual(["AAAAAA", "BBBBBB", "CCCCCC"]);
    expect(await sql(server, "SELECT * FROM badges WHERE board = 'power'")).toHaveLength(3);
    // The badge shows on the live board, and the account's own list.
    const board = await get(server, f.token, "/v1/leaderboard?board=power");
    expect(board.entries.find((e: { name: string }) => e.name === "AAAAAA").badge).toBe(1);
    expect(board.entries.find((e: { name: string }) => e.name === "DDDDDD").badge).toBe(0);
  });

  test("the owner of a badge sees it in their hall reply", async () => {
    const f = await fighter(server);
    await get(server, f.token, "/v1/state");
    await server.env.DB.prepare("INSERT INTO badges (account_id, key, server, board, rank, awarded_at) VALUES (?, 'old:power:2', 'old', 'power', 2, 1)").bind(f.id).run();
    server.now += ERA_TRANSITION_MS + 1000;
    expect((await get(server, f.token, "/v1/hall")).myBadges).toContain(2);
  });
});
