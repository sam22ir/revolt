-- Lantern posts, the academy and the alliance shop (GDD §4.7). Posts are rows of alliance_buildings like every building.
-- The lesson the leader marked for everyone.
ALTER TABLE alliance_treasury ADD COLUMN first_lesson TEXT;

-- Victories members won near a lit post: enough of them on the day the army comes, and it turns back. `id` is the march or the rally.
CREATE TABLE alliance_lantern_wins (
  id TEXT NOT NULL,
  alliance_id TEXT NOT NULL,
  post TEXT NOT NULL,
  at INTEGER NOT NULL,
  PRIMARY KEY (alliance_id, post, id)
);

-- The army's visits that are over, one a day at most: the row is the mark that a visit was settled, whatever read it first.
CREATE TABLE alliance_lantern_raids (
  alliance_id TEXT NOT NULL,
  day INTEGER NOT NULL,
  post TEXT NOT NULL,
  held INTEGER NOT NULL,
  at INTEGER NOT NULL,
  PRIMARY KEY (alliance_id, day)
);
