import type { Db } from "./db.ts";

export interface PushToken {
  readonly token: string;
  readonly locale: string;
}

/** Remembers (or moves to this account) a device's push token. */
export const saveToken = (db: Db, token: string, accountId: string, server: string, locale: string, now: number) =>
  db
    .prepare("INSERT INTO push_tokens (token, account_id, server, locale, updated_at) VALUES (?, ?, ?, ?, ?) ON CONFLICT (token) DO UPDATE SET account_id = excluded.account_id, server = excluded.server, locale = excluded.locale, updated_at = excluded.updated_at")
    .bind(token, accountId, server, locale, now)
    .run();

export const tokensOfServer = async (db: Db, server: string): Promise<PushToken[]> =>
  (await db.prepare("SELECT token, locale FROM push_tokens WHERE server = ?").bind(server).all<PushToken>()).results;

export const dropTokens = async (db: Db, tokens: readonly string[]): Promise<void> => {
  for (const t of tokens) await db.prepare("DELETE FROM push_tokens WHERE token = ?").bind(t).run();
};

/** Marks announcement `kind` as sent to `server`; true only for the call that recorded it (so it goes out once). */
export const claimAnnouncement = async (db: Db, server: string, kind: string, now: number): Promise<boolean> =>
  (await db.prepare("INSERT OR IGNORE INTO era_pushes (server, kind, at) VALUES (?, ?, ?)").bind(server, kind, now).run()).meta.changes === 1;

/** Forgets what was announced to `server` (the admin preview moves its dates, so it may announce again). */
export const forgetAnnouncements = async (db: Db, server: string): Promise<void> => {
  await db.prepare("DELETE FROM era_pushes WHERE server = ?").bind(server).run();
};
