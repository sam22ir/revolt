-- Player safety and numbers (GDD §4.7, docs/release.md).
-- Players someone does not want to read: their messages are hidden on that player's phone.
CREATE TABLE chat_blocks (
  account_id TEXT NOT NULL,
  blocked_id TEXT NOT NULL,
  at INTEGER NOT NULL,
  PRIMARY KEY (account_id, blocked_id)
);

-- A reported message, with its words as the room held them. One report per player and message.
CREATE TABLE chat_reports (
  reporter_id TEXT NOT NULL,
  alliance_id TEXT NOT NULL,
  message_id INTEGER NOT NULL,
  author_id TEXT NOT NULL,
  text TEXT NOT NULL,
  at INTEGER NOT NULL,
  PRIMARY KEY (reporter_id, alliance_id, message_id)
);
CREATE INDEX chat_reports_author ON chat_reports (author_id, at);

-- Players who may read but not write for a while: enough different players reported them.
CREATE TABLE chat_mutes (
  account_id TEXT PRIMARY KEY,
  until INTEGER NOT NULL
);

-- Counts for each day, worked out once a night from what is stored anyway: how many came, came back, and where new players are in the
-- opening. No account, name or device is kept here.
CREATE TABLE stats_days (
  day INTEGER NOT NULL,
  name TEXT NOT NULL,
  n INTEGER NOT NULL,
  PRIMARY KEY (day, name)
);
