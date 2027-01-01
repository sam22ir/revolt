import type { World } from "@revolt/rules";
import type { Db } from "./db.ts";

/** The regions this server's movement holds or has held, for the production rules. */
export const loadWorld = (db: Db, server: string): Promise<World> => worldWhere(db, "server = ?", server);

/** The same for the map an account's camp stands on. */
export const loadWorldOf = (db: Db, accountId: string): Promise<World> => worldWhere(db, "server = (SELECT server FROM accounts WHERE id = ?)", accountId);

const worldWhere = async (db: Db, where: string, value: string): Promise<World> => {
  const { results } = await db
    .prepare(`SELECT region, from_at, until_at FROM liberations WHERE ${where}`)
    .bind(value)
    .all<{ region: number; from_at: number; until_at: number | null }>();
  return { liberations: results.map((r) => ({ region: r.region, from: r.from_at, until: r.until_at })) };
};

/**
 * Records a liberation unless the region is already held. Idempotent: a retry after a crash
 * (the battle is deterministic, so the map repeats it) changes nothing.
 */
export const openLiberation = (db: Db, server: string, region: number, allianceId: string | null, from: number): Promise<{ meta: { changes: number } }> =>
  db
    .prepare(
      `INSERT INTO liberations (server, region, alliance_id, from_at, until_at)
       SELECT ?, ?, ?, ?, NULL WHERE NOT EXISTS (SELECT 1 FROM liberations WHERE server = ? AND region = ? AND until_at IS NULL)`,
    )
    .bind(server, region, allianceId, from, server, region)
    .run();

/**
 * Closes a region's liberation at `until` (the region returns to the Iron Crown). Idempotent: a region already colonial again
 * changes nothing. The map writes this first, then drops the zone from the alliance's territory.
 */
export const closeLiberation = (db: Db, server: string, region: number, until: number): Promise<{ meta: { changes: number } }> =>
  db.prepare("UPDATE liberations SET until_at = ? WHERE server = ? AND region = ? AND until_at IS NULL").bind(until, server, region).run();
