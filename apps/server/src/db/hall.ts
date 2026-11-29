import { BADGE_BOARDS, BADGE_PLACES, HALL_BOARDS, type HallBoardId } from "@revolt/rules";
import type { Db } from "./db.ts";
import { allianceBoard, powerBoard, territoryBoard, type BoardQuery } from "./live.ts";

const boardQuery = (board: HallBoardId, server: string): BoardQuery =>
  board === "power" || board === "regions" ? powerBoard(server, board) : board === "alliance" ? allianceBoard(server) : territoryBoard(server);

const ORDERED = "ORDER BY score DESC, reached ASC, name ASC";

/** Whether the colonial era's winners of `server` are already frozen. */
export const hallFrozenAt = async (db: Db, server: string): Promise<number | null> => {
  const row = await db.prepare("SELECT frozen_at FROM hall_runs WHERE server = ?").bind(server).first<{ frozen_at: number }>();
  return row === null ? null : row.frozen_at;
};

/**
 * Freezes the top places of every board for `server` and hands the top places of the player boards a badge. One batch
 * of INSERT OR IGNORE statements, so it is atomic and running it twice changes nothing: the first run is the record.
 * The caller only asks once the server has left the colonial era.
 */
export const freezeHall = async (db: Db, server: string, now: number): Promise<void> => {
  const statements = [db.prepare("INSERT OR IGNORE INTO hall_runs (server, frozen_at) VALUES (?, ?)").bind(server, now)];
  for (const board of HALL_BOARDS) {
    const q = boardQuery(board, server);
    statements.push(
      db
        .prepare(
          `INSERT OR IGNORE INTO hall_of_heroes (server, board, rank, name, score)
           SELECT ?, ?, ROW_NUMBER() OVER (${ORDERED}), name, score FROM (${q.inner}) ${ORDERED} LIMIT ?`,
        )
        .bind(server, board, ...q.binds, BADGE_PLACES),
    );
  }
  for (const board of BADGE_BOARDS) {
    const q = boardQuery(board, server);
    statements.push(
      db
        .prepare(
          `INSERT OR IGNORE INTO badges (account_id, key, server, board, rank, awarded_at)
           SELECT id, ? || ':' || ? || ':' || rank, ?, ?, rank, ? FROM
             (SELECT id, ROW_NUMBER() OVER (${ORDERED}) AS rank FROM (${q.inner}) ${ORDERED} LIMIT ?)`,
        )
        .bind(server, board, server, board, now, ...q.binds, BADGE_PLACES),
    );
  }
  await db.batch(statements);
};

export interface HallRow {
  readonly board: string;
  readonly rank: number;
  readonly name: string;
  readonly score: number;
}

export const loadHall = async (db: Db, server: string): Promise<HallRow[]> =>
  (await db.prepare("SELECT board, rank, name, score FROM hall_of_heroes WHERE server = ? ORDER BY board, rank").bind(server).all<HallRow>()).results;

/** The best badge place (1 to 3) of each account in `ids`; accounts without a badge are absent. */
export const bestBadges = async (db: Db, ids: readonly string[]): Promise<Map<string, number>> => {
  if (ids.length === 0) return new Map();
  const r = await db
    .prepare(`SELECT account_id AS id, MIN(rank) AS rank FROM badges WHERE account_id IN (${ids.map(() => "?").join(", ")}) GROUP BY account_id`)
    .bind(...ids)
    .all<{ id: string; rank: number }>();
  return new Map(r.results.map((x) => [x.id, x.rank]));
};

/** Every badge place the account holds, best first. */
export const badgesOf = async (db: Db, accountId: string): Promise<number[]> =>
  (await db.prepare("SELECT rank FROM badges WHERE account_id = ? ORDER BY rank, awarded_at").bind(accountId).all<{ rank: number }>()).results.map((r) => r.rank);
