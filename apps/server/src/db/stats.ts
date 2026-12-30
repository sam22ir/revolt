import type { Db } from "./db.ts";

const DAY_MS = 24 * 60 * 60_000;

/**
 * The night's count (the daily cron), for the 24 hours before `now`: how many players came for the first time (`new`), were here
 * (`active`), came back the day after their first (`back_1`, of `from_1`) and a week after (`back_7`, of `from_7`), and at which stage of
 * the opening the new ones are (`guide_<stage>`). Worked out from stored times, so playing costs no extra write. Run twice it writes the
 * same.
 */
export const recordStats = async (db: Db, now: number): Promise<Record<string, number>> => {
  const seen = "MAX(a.created_at, COALESCE(a.last_seen_at, 0), COALESCE((SELECT MAX(s.last_used_at) FROM sessions s WHERE s.account_id = a.id), 0), COALESCE((SELECT b.updated_at FROM bases b WHERE b.account_id = a.id), 0))";
  const cohort = (days: number): string => `a.created_at > ?1 - ${(days + 1) * DAY_MS} AND a.created_at <= ?1 - ${days * DAY_MS}`;
  const r = await db
    .prepare(
      `SELECT 'new' AS name, COUNT(*) AS n FROM accounts a WHERE ${cohort(0)}
       UNION ALL SELECT 'active', COUNT(*) FROM accounts a WHERE ${seen} > ?1 - ${DAY_MS}
       UNION ALL SELECT 'from_1', COUNT(*) FROM accounts a WHERE ${cohort(1)}
       UNION ALL SELECT 'back_1', COUNT(*) FROM accounts a WHERE ${cohort(1)} AND ${seen} > ?1 - ${DAY_MS}
       UNION ALL SELECT 'from_7', COUNT(*) FROM accounts a WHERE ${cohort(7)}
       UNION ALL SELECT 'back_7', COUNT(*) FROM accounts a WHERE ${cohort(7)} AND ${seen} > ?1 - ${DAY_MS}
       UNION ALL SELECT 'guide_' || COALESCE(json_extract(b.guide, '$.stage'), 'none'), COUNT(*) FROM accounts a JOIN bases b ON b.account_id = a.id WHERE ${cohort(0)} GROUP BY 1`,
    )
    .bind(now)
    .all<{ name: string; n: number }>();
  const day = Math.floor(now / DAY_MS);
  if (r.results.length > 0) await db.batch(r.results.map((x) => db.prepare("INSERT INTO stats_days (day, name, n) VALUES (?, ?, ?) ON CONFLICT (day, name) DO UPDATE SET n = excluded.n").bind(day, x.name, x.n)));
  return Object.fromEntries(r.results.map((x) => [x.name, x.n]));
};
