import { DatabaseSync } from "node:sqlite";
import { describe, expect, test } from "vitest";
import type { MapSql } from "../src/map/map-sql.ts";
import { MapService } from "../src/map/map-service.ts";
import { seededRng } from "@revolt/rules";
import { migrate } from "./harness.ts";
import { sqliteDb } from "./sqlite-db.ts";

/**
 * Cloudflare counts every row a map reads (free: 5 million a day), and the map's Durable Object sleeps between two beats of the neighbours:
 * whatever a start or a beat reads is paid thousands of times a day. On 29 December 2026 a start that read 109,000 rows closed the game.
 */
const setUp = () => {
  const sqlite = new DatabaseSync(":memory:");
  const asked: { query: string; bound: (string | number | null)[] }[] = [];
  const sql: MapSql = {
    exec: (q, ...b) => {
      asked.push({ query: q, bound: b });
      return sqlite.prepare(q).all(...b) as never;
    },
  };
  let n = 0;
  const { db, close } = sqliteDb();
  const wake = (): MapService => new MapService({ sql, db, random: seededRng(7), newId: () => `id-${++n}`, neighbours: true });
  /** The statements asked since the last call that go through the whole list of targets. */
  const wholeReads = (): string[] => {
    const seen = asked.splice(0).filter((a) => /\bnpcs\b/.test(a.query) && !/^\s*(CREATE|INSERT|ALTER)/.test(a.query));
    return seen
      .filter((a) => (sqlite.prepare(`EXPLAIN QUERY PLAN ${a.query}`).all(...a.bound) as { detail: string }[]).some((p) => /^SCAN npcs(?! USING (COVERING )?INDEX npcs_(region|camp|down))/.test(p.detail)))
      .map((a) => a.query);
  };
  return { wake, wholeReads, close, ready: () => migrate(db) };
};

describe("what the map reads", () => {
  test("a map is put in order once; a later start does not go through its targets", () => {
    const { wake, wholeReads, close } = setUp();
    wake();
    expect(wholeReads().length).toBeGreaterThan(0);
    wake();
    expect(wholeReads()).toEqual([]);
    close();
  });

  test("a beat of the neighbours while somebody looks does not go through the targets either", async () => {
    const { wake, wholeReads, close, ready } = setUp();
    await ready();
    let now = 1_800_000_000_000;
    const viewer = { accountId: "a", handle: "A", allianceId: null, allianceTag: null };
    wake().view(viewer, now);
    wholeReads();
    let beats = 0;
    let stirred = 0;
    let filled = 0;
    for (let i = 0; i < 150; i++) {
      // Asleep between two beats, as on Cloudflare.
      const map = wake();
      const events = await map.settle(now, ["a"]);
      for (const e of events) if (e.type === "neighbours_changed") map.npcViews(e.added);
      const due = map.nextDueAt(["a"]);
      const whole = wholeReads();
      // Only a beat that puts new targets on the map looks where the others stand.
      if (whole.some((q) => q.startsWith("SELECT level, COUNT"))) filled += 1;
      else if (!events.some((e) => e.type === "neighbours_changed" && e.added.length > 0)) expect(whole).toEqual([]);
      beats += 1;
      if (events.length > 0) stirred += 1;
      now = Math.max(now + 1000, due ?? now + 60_000);
    }
    expect(beats).toBe(150);
    expect(stirred).toBeGreaterThan(20);
    expect(filled).toBeLessThan(75);
    close();
  }, 60_000);
});
