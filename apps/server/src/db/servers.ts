import type { Db, DbStatement } from "./db.ts";

/** Records that `server` opened at `now`, unless it already has an opening. For a batch with the first account's insert. */
export const recordServerOpened = (db: Db, server: string, now: number): DbStatement =>
  db.prepare("INSERT OR IGNORE INTO servers (id, opened_at) VALUES (?, ?)").bind(server, now);

/** When `server` opened, or null if it has no recorded opening yet. */
export const serverOpenedAt = async (db: Db, server: string): Promise<number | null> => {
  const row = await db.prepare("SELECT opened_at FROM servers WHERE id = ?").bind(server).first<{ opened_at: number }>();
  return row === null ? null : row.opened_at;
};
