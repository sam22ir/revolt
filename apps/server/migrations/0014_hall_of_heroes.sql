-- Hall of Heroes: the leaders of each board when a server leaves the colonial era, frozen once, plus the badges the top
-- places of the player boards earn. A badge belongs to the account, so it follows the player; like the other live tables it
-- has no foreign key, and the daily cleanup deletes an account's badges explicitly.
CREATE TABLE hall_runs (
  server TEXT PRIMARY KEY,
  frozen_at INTEGER NOT NULL
);

CREATE TABLE hall_of_heroes (
  server TEXT NOT NULL,
  board TEXT NOT NULL,
  rank INTEGER NOT NULL,
  name TEXT NOT NULL,
  score INTEGER NOT NULL,
  PRIMARY KEY (server, board, rank)
);

CREATE TABLE badges (
  account_id TEXT NOT NULL,
  key TEXT NOT NULL,
  server TEXT NOT NULL,
  board TEXT NOT NULL,
  rank INTEGER NOT NULL,
  awarded_at INTEGER NOT NULL,
  PRIMARY KEY (account_id, key)
);
