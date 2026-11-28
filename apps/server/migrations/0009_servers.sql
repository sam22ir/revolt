-- When each game server opened (era plan): it leaves the liberation era 14 days later, with a notice 3 days before.
-- Servers that already have accounts are recorded as opening now, so their 14 days start at this deploy, never earlier.
-- New servers are recorded by the first guest account created on them.
CREATE TABLE servers (
  id TEXT PRIMARY KEY,
  opened_at INTEGER NOT NULL
);

INSERT INTO servers (id, opened_at)
SELECT DISTINCT server, CAST(strftime('%s', 'now') AS INTEGER) * 1000 FROM accounts;
