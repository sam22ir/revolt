import { REPORT_MUTE_MS, REPORT_WINDOW_MS, REPORTS_TO_MUTE } from "@revolt/rules";
import type { Db, DbStatement } from "./db.ts";

/** The names of the players this one does not want to read, as they are called now. */
export const loadBlocked = async (db: Db, accountId: string): Promise<string[]> =>
  (await db.prepare("SELECT a.handle FROM chat_blocks b JOIN accounts a ON a.id = b.blocked_id WHERE b.account_id = ? ORDER BY a.handle").bind(accountId).all<{ handle: string }>()).results.map((r) => r.handle);

export const blockStatement = (db: Db, accountId: string, blockedId: string, now: number): DbStatement =>
  db.prepare("INSERT OR IGNORE INTO chat_blocks (account_id, blocked_id, at) VALUES (?, ?, ?)").bind(accountId, blockedId, now);

export const unblockStatement = (db: Db, accountId: string, blockedId: string): DbStatement => db.prepare("DELETE FROM chat_blocks WHERE account_id = ? AND blocked_id = ?").bind(accountId, blockedId);

export const isMuted = async (db: Db, accountId: string, now: number): Promise<boolean> => (await db.prepare("SELECT 1 AS x FROM chat_mutes WHERE account_id = ? AND until > ?").bind(accountId, now).first()) !== null;

/**
 * Keeps a report, and silences the author once REPORTS_TO_MUTE different players reported them within REPORT_WINDOW_MS. One batch, so two
 * reports at the same moment are both counted.
 */
export const reportStatements = (db: Db, r: { readonly reporterId: string; readonly allianceId: string; readonly messageId: number; readonly authorId: string; readonly text: string; readonly now: number }): DbStatement[] => [
  db
    .prepare("INSERT OR IGNORE INTO chat_reports (reporter_id, alliance_id, message_id, author_id, text, at) VALUES (?, ?, ?, ?, ?, ?)")
    .bind(r.reporterId, r.allianceId, r.messageId, r.authorId, r.text, r.now),
  db
    .prepare(
      `INSERT INTO chat_mutes (account_id, until) SELECT ?1, ?2 WHERE (SELECT COUNT(DISTINCT reporter_id) FROM chat_reports WHERE author_id = ?1 AND at > ?3) >= ?4
       ON CONFLICT (account_id) DO UPDATE SET until = MAX(until, excluded.until)`,
    )
    .bind(r.authorId, r.now + REPORT_MUTE_MS, r.now - REPORT_WINDOW_MS, REPORTS_TO_MUTE),
];

/** Daily housekeeping: silences that are over, and reports older than 90 days. */
export const pruneChatSafety = async (db: Db, now: number): Promise<void> => {
  await db.batch([db.prepare("DELETE FROM chat_mutes WHERE until <= ?").bind(now), db.prepare("DELETE FROM chat_reports WHERE at < ?").bind(now - 90 * 24 * 60 * 60_000)]);
};
