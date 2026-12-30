-- The alliance village (GDD §4.7). Buildings have levels: one that stood before is of level 1. While a building is raised its row goes
-- back to 'building' and keeps the level it works at.
ALTER TABLE alliance_buildings ADD COLUMN level INTEGER NOT NULL DEFAULT 0;
UPDATE alliance_buildings SET level = 1 WHERE status = 'done';
-- When the workers will be done, once all of them are there.
ALTER TABLE alliance_buildings ADD COLUMN finish_at INTEGER;
-- Where the workers came from, so their column is seen on the map and walks home again. Empty for those already out.
ALTER TABLE alliance_worker_marches ADD COLUMN from_x INTEGER;
ALTER TABLE alliance_worker_marches ADD COLUMN from_y INTEGER;

-- Points members gave to each alliance lesson. Its level follows from them (rules: alliance-lessons.ts). No foreign key, like the treasury:
-- the rows go in the same batch as the alliance.
CREATE TABLE alliance_lessons (
  alliance_id TEXT NOT NULL,
  lesson TEXT NOT NULL,
  points INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (alliance_id, lesson)
);

-- What a player did for and got from their alliance on one day (rules: missionDay). It holds the daily limits; old days are dropped.
CREATE TABLE alliance_days (
  account_id TEXT NOT NULL,
  day INTEGER NOT NULL,
  gives INTEGER NOT NULL DEFAULT 0,
  sent INTEGER NOT NULL DEFAULT 0,
  taken INTEGER NOT NULL DEFAULT 0,
  chests INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (account_id, day)
);

-- A chest for every member when one of them wins big. `id` is the march or the rally, so a win counts once. Written by the map.
CREATE TABLE alliance_chests (
  id TEXT PRIMARY KEY,
  alliance_id TEXT NOT NULL,
  kind TEXT NOT NULL,
  level INTEGER NOT NULL,
  handle TEXT NOT NULL,
  at INTEGER NOT NULL
);
CREATE INDEX alliance_chests_alliance ON alliance_chests (alliance_id, at);
CREATE TABLE alliance_chests_opened (
  chest_id TEXT NOT NULL,
  account_id TEXT NOT NULL,
  PRIMARY KEY (chest_id, account_id)
);
