import { capturedZoneOf, type CapturedZone } from "@revolt/rules";
import type { Db, DbStatement } from "./db.ts";

interface ZoneRow {
  readonly alliance_id: string;
  readonly region: number;
  readonly x: number;
  readonly y: number;
}

/** The zones one alliance holds. */
export const loadZones = async (db: Db, allianceId: string): Promise<CapturedZone[]> => {
  const r = await db.prepare("SELECT alliance_id, region, x, y FROM alliance_zones WHERE alliance_id = ? ORDER BY region").bind(allianceId).all<ZoneRow>();
  return r.results.map((z) => capturedZoneOf(z.region, z.x, z.y));
};

/** Every alliance's zones on this server, keyed by alliance id. */
export const loadServerZones = async (db: Db, server: string): Promise<Map<string, CapturedZone[]>> => {
  const r = await db.prepare("SELECT alliance_id, region, x, y FROM alliance_zones WHERE server = ? ORDER BY region").bind(server).all<ZoneRow>();
  const out = new Map<string, CapturedZone[]>();
  for (const z of r.results) out.set(z.alliance_id, [...(out.get(z.alliance_id) ?? []), capturedZoneOf(z.region, z.x, z.y)]);
  return out;
};

/**
 * Records a captured zone. Idempotent: a retry after a crash (the battle is deterministic) changes nothing, and nothing is
 * recorded for an alliance that no longer exists, so a zone never outlives its alliance.
 */
export const openZone = (db: Db, server: string, allianceId: string, region: number, x: number, y: number, now: number): Promise<{ meta: { changes: number } }> =>
  db
    .prepare(
      `INSERT OR IGNORE INTO alliance_zones (server, region, alliance_id, x, y, captured_at)
       SELECT ?, ?, id, ?, ?, ? FROM alliances WHERE id = ?`,
    )
    .bind(server, region, x, y, now, allianceId)
    .run();

/** Statement that removes a zone from its alliance's territory (the liberation is closed separately, by the map). */
export const dropZoneStatement = (db: Db, server: string, region: number): DbStatement =>
  db.prepare("DELETE FROM alliance_zones WHERE server = ? AND region = ?").bind(server, region);
