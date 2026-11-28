-- Rallies an alliance won (alliance design, step 2): each win adds donation points to the treasury once. The row is written in
-- the same batch as the points, so a retry after a crash (the map resolves a rally once, but the write can run again) adds
-- them only once. The primary key is the rally.
CREATE TABLE alliance_rally_wins (
  rally_id TEXT PRIMARY KEY,
  server TEXT NOT NULL,
  alliance_id TEXT NOT NULL,
  points INTEGER NOT NULL,
  won_at INTEGER NOT NULL
);
CREATE INDEX alliance_rally_wins_alliance ON alliance_rally_wins(alliance_id);
