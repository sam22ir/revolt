import { DatabaseSync } from "node:sqlite";
import { seededRng } from "@revolt/rules";
import { expect, test } from "vitest";
import { MapHost, type MapSocket } from "../src/map/map-host.ts";
import { MapService } from "../src/map/map-service.ts";
import type { MapSql } from "../src/map/map-sql.ts";
import { sqliteDb } from "../test/sqlite-db.ts";

/**
 * How many players one world map can carry (`pnpm --filter @revolt/server bench:map`).
 *
 * Every change on the map (a march leaving, a battle, a new base) sends the whole map to every connected player, and one
 * Durable Object does all of a map's work, one thing at a time. This measures that push with the real MapService and MapHost
 * on `node:sqlite`: how long the map is busy for one change, and how much it sends. It needs no network and touches nothing
 * remote. A Worker's CPU is not this machine's, so read the numbers as orders of magnitude and watch how they grow.
 */
const PLAYERS = [50, 100, 200, 400, 800];
/** What a busy evening looks like: changes per online player per minute (a march out, its battle, its way home). */
const CHANGES_PER_PLAYER_PER_MINUTE = 0.5;
const REPEAT = 5;
const T0 = Date.UTC(2026, 9, 1, 12);

const world = async (players: number) => {
  const sqlite = new DatabaseSync(":memory:");
  const sql: MapSql = { exec: (q, ...b) => sqlite.prepare(q).all(...b) as never };
  let id = 0;
  const service = new MapService({ sql, db: sqliteDb().db, random: seededRng(7), newId: () => `id-${++id}` });
  const sockets: MapSocket[] = [];
  const sent = { bytes: 0, messages: 0 };
  const host = new MapHost(service, { sockets: () => sockets, setAlarm: async () => undefined, realNow: () => T0 });
  for (let i = 0; i < players; i++) {
    const accountId = `player-${i}`;
    await host.run(T0, (s) => s.view({ accountId, handle: `Player${i}`, allianceId: null, allianceTag: null }, T0));
  }
  for (let i = 0; i < players; i++) {
    sockets.push({
      accountId: `player-${i}`,
      send: (d) => {
        sent.bytes += d.length;
        sent.messages += 1;
      },
    });
  }
  return { host, sent };
};

test("one map change, by players online", async () => {
  const rows = [];
  for (const players of PLAYERS) {
    const { host, sent } = await world(players);
    const start = performance.now();
    for (let i = 0; i < REPEAT; i++) await host.run(T0, () => ({ value: null, events: [{ type: "map_changed" }] }));
    const ms = (performance.now() - start) / REPEAT;
    expect(sent.messages).toBe(players * REPEAT);
    const perSecond = (players * CHANGES_PER_PLAYER_PER_MINUTE) / 60;
    rows.push({
      "players online": players,
      "map size (KB)": Number((sent.bytes / sent.messages / 1024).toFixed(1)),
      "busy per change (ms)": Number(ms.toFixed(1)),
      "sent per change (MB)": Number((sent.bytes / REPEAT / 1048576).toFixed(2)),
      "changes a second": Number(perSecond.toFixed(1)),
      "map busy (%)": Math.round((ms * perSecond) / 10),
    });
  }
  // Written straight out: the test runner hides console output of passing tests.
  const lines = [Object.keys(rows[0] ?? {}).join(" | "), ...rows.map((r) => Object.values(r).join(" | "))];
  process.stdout.write(`\n${lines.join("\n")}\n`);
}, 300_000);
