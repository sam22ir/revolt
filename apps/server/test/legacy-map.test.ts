import { baseSiteOk, MAP_SIZE, NPC_COUNT_BY_LEVEL, STRONGHOLD_LEVEL, regionsOf } from "@revolt/rules";
import { DatabaseSync } from "node:sqlite";
import { describe, expect, test } from "vitest";
import { MapService } from "../src/map/map-service.ts";
import type { MapSql } from "../src/map/map-sql.ts";
import { sqliteDb } from "./sqlite-db.ts";

const T0 = Date.UTC(2026, 9, 1, 12);

describe("a map created before strongholds", () => {
  test("keeps its roaming NPCs, gains one stronghold per region, and a rally on a vanished NPC resolves", async () => {
    const sqlite = new DatabaseSync(":memory:");
    // The schema as it was before `region_id`.
    sqlite.exec("CREATE TABLE meta (key TEXT PRIMARY KEY, value)");
    sqlite.exec("CREATE TABLE npcs (id TEXT PRIMARY KEY, level INTEGER NOT NULL, x INTEGER NOT NULL, y INTEGER NOT NULL, respawn_at INTEGER)");
    sqlite.exec("INSERT INTO meta (key, value) VALUES ('terrain_seed', 42)");
    // Made at today's size, so it is migrated, not started afresh (that has its own test).
    sqlite.exec(`INSERT INTO meta (key, value) VALUES ('map_size', ${MAP_SIZE})`);
    // Three places a target may stand, near the map's corner and off the fortresses' ground.
    const spots = Array.from({ length: 60 }, (_, i) => ({ x: 4 + i, y: 5 })).filter((p) => baseSiteOk(42, p.x, p.y)).filter((_, i) => i % 5 === 0).slice(0, 3).map((p) => `${p.x}, ${p.y}`);
    sqlite.exec(`INSERT INTO npcs VALUES ('old-l1', 1, ${spots[0]}, NULL), ('old-l4a', 4, ${spots[1]}, NULL), ('old-l4b', 4, ${spots[2]}, 123), ('wet', 1, 0, 0, NULL)`);
    const sql: MapSql = { exec: (q, ...b) => sqlite.prepare(q).all(...b) as never };
    const { db, close } = sqliteDb();
    // Only what the rally's settle reads: the participant's base is gone, so there is nothing to write back.
    await db.prepare("CREATE TABLE bases (account_id TEXT PRIMARY KEY, state TEXT NOT NULL, version INTEGER NOT NULL, updated_at INTEGER NOT NULL, guide TEXT NOT NULL DEFAULT '{\"stage\":\"done\",\"loot\":[]}')").run();
    let n = 0;
    const service = new MapService({ sql, db, random: () => 0.5, newId: () => `id-${++n}` });

    const rows = sql.exec<{ id: string; level: number; region_id: number | null }>("SELECT id, level, region_id FROM npcs");
    // Level 4 was the strongholds' for a while; since the ladder it is a patrol's again.
    for (const id of ["old-l1", "old-l4a", "old-l4b"]) expect(rows.some((r) => r.id === id), id).toBe(true);
    expect(rows.some((r) => r.id === "wet"), "a target where none may stand is gone").toBe(false);
    const strongholds = rows.filter((r) => r.level === STRONGHOLD_LEVEL);
    expect(strongholds.map((r) => r.region_id).sort((a, b) => (a ?? 0) - (b ?? 0))).toEqual(regionsOf(42).map((r) => r.id));

    // A rally that was marching on an NPC that has gone meanwhile: it must resolve (troops home), not crash or liberate.
    sql.exec(
      `INSERT INTO rallies (id, alliance_id, leader_handle, npc_id, npc_level, from_x, from_y, to_x, to_y, gather_until, arrive_at, return_at, seed, status)
       VALUES ('r1', 'al', 'lead', 'old-l4a', 4, 1, 1, 20, 20, ?, ?, ?, 7, 'open')`,
      T0, T0 + 1000, T0 + 2000,
    );
    sql.exec(
      `INSERT INTO marches (id, account_id, npc_id, npc_level, from_x, from_y, to_x, to_y, troops, seed, depart_at, arrive_at, return_at, phase, rally_id)
       VALUES ('m1', 'acc', 'old-l4a', 4, 1, 1, 20, 20, '{}', 0, ?, ?, ?, 'outbound', 'r1')`,
      T0, T0 + 1000, T0 + 2000,
    );
    sql.exec("DELETE FROM npcs WHERE id = 'old-l4a'");
    await service.settle(T0 + 10_000);
    // Fought nothing (the target is gone), came home and was cleaned up: no rally or march row is left behind.
    expect(sql.exec("SELECT 1 FROM rallies")).toEqual([]);
    expect(sql.exec("SELECT 1 FROM marches")).toEqual([]);
    expect(sql.exec("SELECT 1 FROM liberations")).toEqual([]);
    close();
  });
});

describe("a map from before the ladder", () => {
  test("its strongholds get their own level, the surplus of low levels leaves, and every rung has its targets", async () => {
    const sqlite = new DatabaseSync(":memory:");
    const sql: MapSql = { exec: (q, ...b) => sqlite.prepare(q).all(...b) as never };
    const { db, close } = sqliteDb();
    let n = 0;
    let r = 0;
    const deps = { sql, db, random: () => (r = (r * 9301 + 49297) % 233280) / 233280, newId: () => `id-${++n}` };
    new MapService(deps);
    // Back to how the maps of November looked: strongholds at level 4 (one of them down), 144 patrols, nothing above level 3.
    sql.exec("DELETE FROM npcs WHERE region_id IS NULL");
    sql.exec("UPDATE npcs SET level = 4");
    const down = sql.exec<{ id: string }>("SELECT id FROM npcs LIMIT 1")[0]!.id;
    sql.exec("UPDATE npcs SET respawn_at = 9007199254740991 WHERE id = ?", down);
    for (let i = 0; i < 144; i++) sql.exec("INSERT INTO npcs (id, level, x, y) VALUES (?, 1, ?, ?)", `p${String(i).padStart(3, "0")}`, i, 0);
    sql.exec(
      `INSERT INTO marches (id, account_id, npc_id, npc_level, from_x, from_y, to_x, to_y, troops, seed, depart_at, arrive_at, return_at, phase)
       VALUES ('m1', 'acc', 'p000', 1, 1, 1, 0, 0, '{}', 0, ?, ?, ?, 'outbound')`,
      T0, T0 + 1000, T0 + 2000,
    );
    sql.exec("DELETE FROM meta WHERE key = 'upkeep'");
    new MapService(deps);
    const count = (level: number): number => sql.exec<{ n: number }>("SELECT COUNT(*) AS n FROM npcs WHERE level = ? AND region_id IS NULL", level)[0]!.n;
    NPC_COUNT_BY_LEVEL.forEach((want, i) => expect(count(i + 1), `level ${i + 1}`).toBe(want));
    expect(sql.exec("SELECT 1 FROM npcs WHERE id = 'p000'"), "the target of a march stays").toHaveLength(1);
    const forts = sql.exec<{ level: number }>("SELECT level FROM npcs WHERE region_id IS NOT NULL");
    expect(forts.every((f) => f.level === STRONGHOLD_LEVEL)).toBe(true);
    expect(sql.exec<{ respawn_at: number }>("SELECT respawn_at FROM npcs WHERE id = ?", down)[0]!.respawn_at).toBe(9007199254740991);
    // Loading it again changes nothing.
    const before = sql.exec("SELECT id, level FROM npcs ORDER BY id");
    new MapService(deps);
    expect(sql.exec("SELECT id, level FROM npcs ORDER BY id")).toEqual(before);
    close();
  });

  test("things that grew onto each other's squares are set apart once: targets go elsewhere, a player's camp stays", () => {
    const sqlite = new DatabaseSync(":memory:");
    const sql: MapSql = { exec: (q, ...b) => sqlite.prepare(q).all(...b) as never };
    const { db, close } = sqliteDb();
    let n = 0;
    let r = 0;
    const deps = { sql, db, random: () => (r = (r * 9301 + 49297) % 233280) / 233280, newId: () => `id-${++n}` };
    const first = new MapService(deps);
    const { at } = first.ensureBase({ accountId: "acc", handle: "AAAAAA", allianceId: null, allianceTag: null } as never, T0);
    // A garrison of the third size right behind the camp, and one that a march is on its way to; both were one square before.
    const near = (id: string, x: number): void => void sql.exec("UPDATE npcs SET x = ?, y = ? WHERE id = ?", x, at.y, id);
    const [a, b] = sql.exec<{ id: string }>("SELECT id FROM npcs WHERE level = 15 AND region_id IS NULL ORDER BY id").map((t) => t.id);
    near(a!, at.x - 2);
    near(b!, at.x + 3);
    sql.exec(
      `INSERT INTO marches (id, account_id, npc_id, npc_level, from_x, from_y, to_x, to_y, troops, seed, depart_at, arrive_at, return_at, phase)
       VALUES ('m9', 'acc', ?, 15, 1, 1, 0, 0, '{}', 0, ?, ?, ?, 'outbound')`,
      b!, T0, T0 + 1000, T0 + 2000,
    );
    sql.exec("DELETE FROM meta WHERE key = 'upkeep'");
    new MapService(deps);
    expect(sql.exec("SELECT 1 FROM npcs WHERE id = ?", a!), "it touched the camp").toHaveLength(0);
    expect(sql.exec("SELECT 1 FROM npcs WHERE id = ?", b!), "somebody marches on it").toHaveLength(1);
    expect(sql.exec<{ n: number }>("SELECT COUNT(*) AS n FROM npcs WHERE level = 15 AND region_id IS NULL")[0]!.n).toBe(NPC_COUNT_BY_LEVEL[14]);
    expect(sql.exec("SELECT x, y FROM map_bases WHERE account_id = 'acc'")).toEqual([{ x: at.x, y: at.y }]);
    expect(JSON.parse(String(sql.exec<{ value: string }>("SELECT value FROM meta WHERE key = 'sights'")[0]!.value))).toHaveLength(5);
    close();
  });
});
