-- Push notifications for the era jump (era plan): each device registers its FCM token, and `era_pushes` records which
-- announcement went out to which server, so a cron that runs every few minutes sends each one exactly once.
CREATE TABLE push_tokens (
  token TEXT PRIMARY KEY,
  account_id TEXT NOT NULL,
  server TEXT NOT NULL,
  locale TEXT NOT NULL DEFAULT 'en',
  updated_at INTEGER NOT NULL
);
CREATE INDEX push_tokens_server ON push_tokens (server);

CREATE TABLE era_pushes (
  server TEXT NOT NULL,
  kind TEXT NOT NULL,
  at INTEGER NOT NULL,
  PRIMARY KEY (server, kind)
);
