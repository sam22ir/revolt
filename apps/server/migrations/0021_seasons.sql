-- Seasons (GDD §2.5). Points and damage are rows of `live_awards` (`season:<n>`, `capital:<n>`); these two tables keep what must outlive them.
-- `world` is the number the maps of one world share. The capital of a season falls once: the first to record it wins.
CREATE TABLE season_falls (
  world TEXT NOT NULL,
  season INTEGER NOT NULL,
  fell_at INTEGER NOT NULL,
  -- Who sent the attack that brought it down, and their alliance's tag. Kept as text: the account may be gone one day.
  by_name TEXT NOT NULL,
  by_alliance TEXT,
  PRIMARY KEY (world, season)
);
-- The best of each season, kept for good. `board` is `players` or `alliances`.
CREATE TABLE season_names (
  world TEXT NOT NULL,
  season INTEGER NOT NULL,
  board TEXT NOT NULL,
  rank INTEGER NOT NULL,
  name TEXT NOT NULL,
  tag TEXT,
  score INTEGER NOT NULL,
  PRIMARY KEY (world, season, board, rank)
);
