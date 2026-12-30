import { CONTEST_COUNTED, capitalKey, fortKey, SEASON_NAMES, seasonKey, worldOf, worldServers, type Season } from "@revolt/rules";
import type { Db } from "./db.ts";

const marks = (server: string): string => worldServers(server).map(() => "?").join(", ");

export interface Fall {
  readonly fellAt: number;
  readonly name: string;
  readonly alliance: string | null;
}

export const loadFall = async (db: Db, server: string, index: number): Promise<Fall | null> => {
  const r = await db.prepare("SELECT fell_at, by_name, by_alliance FROM season_falls WHERE world = ? AND season = ?").bind(worldOf(server), index).first<{ fell_at: number; by_name: string; by_alliance: string | null }>();
  return r === null ? null : { fellAt: r.fell_at, name: r.by_name, alliance: r.by_alliance };
};

/** Records that the capital fell. The first record stands. */
export const recordFall = async (db: Db, server: string, index: number, f: Fall): Promise<void> => {
  await db.prepare("INSERT OR IGNORE INTO season_falls (world, season, fell_at, by_name, by_alliance) VALUES (?, ?, ?, ?, ?)").bind(worldOf(server), index, f.fellAt, f.name, f.alliance).run();
};

/** Who fought before the capital opened, how much harm it has taken, and what `accountId` did. One read of the season's rows. */
export const seasonSums = async (db: Db, server: string, s: Season, accountId: string): Promise<{ players: number; damage: number; points: number; mine: number }> => {
  const w = [...worldServers(server)];
  const [players, damage, points, mine] = await Promise.all([
    db.prepare(`SELECT COUNT(DISTINCT account_id) AS n FROM live_awards WHERE key = ? AND server IN (${marks(server)}) AND at < ?`).bind(seasonKey(s.index), ...w, s.capitalAt).first<{ n: number }>(),
    db.prepare(`SELECT COALESCE(SUM(points), 0) AS n FROM live_awards WHERE key = ? AND server IN (${marks(server)})`).bind(capitalKey(s.index), ...w).first<{ n: number }>(),
    db.prepare("SELECT COALESCE(SUM(points), 0) AS n FROM live_awards WHERE account_id = ? AND key = ? AND at < ?").bind(accountId, seasonKey(s.index), s.closesAt).first<{ n: number }>(),
    db.prepare("SELECT COALESCE(SUM(points), 0) AS n FROM live_awards WHERE account_id = ? AND key = ?").bind(accountId, capitalKey(s.index)).first<{ n: number }>(),
  ]);
  return { players: players?.n ?? 0, damage: damage?.n ?? 0, points: points?.n ?? 0, mine: mine?.n ?? 0 };
};

export interface NameRow {
  readonly board: "players" | "alliances";
  readonly rank: number;
  readonly name: string;
  readonly tag: string | null;
  readonly score: number;
}

const ORDER = "score DESC, reached ASC, name ASC";
const PLAYERS = (server: string): string => `SELECT a.handle AS name, al.tag AS tag, SUM(l.points) AS score, MAX(l.at) AS reached FROM live_awards l JOIN accounts a ON a.id = l.account_id
  LEFT JOIN alliance_members m ON m.account_id = l.account_id LEFT JOIN alliances al ON al.id = m.alliance_id WHERE l.key = ? AND l.server IN (${marks(server)}) AND l.at < ? GROUP BY l.account_id`;
const ALLIANCES = (server: string): string => `SELECT al.name AS name, al.tag AS tag, SUM(l.points) AS score, MAX(l.at) AS reached FROM live_awards l
  JOIN alliance_members m ON m.account_id = l.account_id JOIN alliances al ON al.id = m.alliance_id WHERE l.key = ? AND l.server IN (${marks(server)}) AND l.at < ? GROUP BY al.id`;

/** The leaders as they stand, the best first. */
export const seasonLeaders = async (db: Db, server: string, s: Season, limit: number): Promise<NameRow[]> => {
  const out: NameRow[] = [];
  for (const [board, inner] of [["players", PLAYERS(server)], ["alliances", ALLIANCES(server)]] as const) {
    const r = await db.prepare(`SELECT name, tag, score FROM (${inner}) ORDER BY ${ORDER} LIMIT ?`).bind(seasonKey(s.index), ...worldServers(server), s.closesAt, limit).all<{ name: string; tag: string | null; score: number }>();
    r.results.forEach((x, i) => out.push({ board, rank: i + 1, ...x }));
  }
  return out;
};

/** Writes the names of a season that is over. Running it again changes nothing. */
export const keepNames = async (db: Db, server: string, s: Season): Promise<void> => {
  const kept = await db.prepare("SELECT 1 AS x FROM season_names WHERE world = ? AND season = ? LIMIT 1").bind(worldOf(server), s.index).first();
  if (kept !== null) return;
  const rows = await seasonLeaders(db, server, s, SEASON_NAMES);
  if (rows.length === 0) return;
  await db.batch(
    rows.map((r) => db.prepare("INSERT OR IGNORE INTO season_names (world, season, board, rank, name, tag, score) VALUES (?, ?, ?, ?, ?, ?, ?)").bind(worldOf(server), s.index, r.board, r.rank, r.name, r.tag, r.score)),
  );
};

/** The names of past seasons, the latest first, with how each ended. */
export const pastSeasons = async (db: Db, server: string, before: number, limit: number): Promise<{ season: number; fall: Fall | null; names: NameRow[] }[]> => {
  const r = await db.prepare("SELECT season, board, rank, name, tag, score FROM season_names WHERE world = ? AND season <= ? AND season > ? AND rank <= 3 ORDER BY season DESC, board DESC, rank").bind(worldOf(server), before, before - limit).all<NameRow & { season: number }>();
  const out: { season: number; fall: Fall | null; names: NameRow[] }[] = [];
  for (const { season, ...name } of r.results) {
    let entry = out.find((x) => x.season === season);
    if (entry === undefined) {
      entry = { season, fall: await loadFall(db, server, season), names: [] };
      out.push(entry);
    }
    entry.names.push(name);
  }
  return out;
};

export interface ContestRow {
  readonly id: string;
  readonly name: string;
  readonly tag: string;
  readonly score: number;
}

/** The alliances of the world by the harm their best members did to the great fort of `week`, the best first. */
export const contestBoard = async (db: Db, server: string, week: number, limit: number): Promise<ContestRow[]> => {
  const prefix = fortKey(week, "");
  const r = await db
    .prepare(
      `SELECT al.id AS id, al.name AS name, al.tag AS tag, SUM(p.points) AS score FROM
         (SELECT key, account_id, points, at, ROW_NUMBER() OVER (PARTITION BY key ORDER BY points DESC, at ASC) AS place FROM
           (SELECT key, account_id, SUM(points) AS points, MAX(at) AS at FROM live_awards WHERE key > ? AND key < ? AND server IN (${marks(server)}) GROUP BY key, account_id)) p
       JOIN alliances al ON al.id = substr(p.key, ?) WHERE p.place <= ? GROUP BY al.id ORDER BY score DESC, MAX(p.at) ASC, name ASC LIMIT ?`,
    )
    .bind(prefix, `${prefix}~`, ...worldServers(server), prefix.length + 1, CONTEST_COUNTED, limit)
    .all<ContestRow>();
  return r.results;
};
