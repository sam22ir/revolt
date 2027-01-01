-- Soldiers build for the alliance (packages/rules/src/alliance-work.ts): what is done so far, in soldier-milliseconds, and when that was
-- counted. `workers` is now the number of soldiers at the site.
ALTER TABLE alliance_buildings ADD COLUMN work_done REAL NOT NULL DEFAULT 0;
ALTER TABLE alliance_buildings ADD COLUMN work_at INTEGER;
-- Under the old rule a build waited for the last of its workers. Those already there get the building done an hour after it was started.
UPDATE alliance_buildings SET finish_at = started_at + 3600000 WHERE status = 'building' AND workers > 0 AND finish_at IS NULL;
