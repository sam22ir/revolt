-- Alliance buildings (alliance design, step 2): the treasury's donation points, each build site, and the worker
-- troops on their way to a site or working on it. The HQ itself stays on the map (alliance_hqs).

-- Donation points earned by the alliance (1 per donated unit). The alliance level follows from this total.
-- No foreign keys to alliances or accounts here: an alliance that ends clears these rows in the same batch as its own
-- deletion (see endAllianceBuildingsStatements), so nothing is left pointing at a deleted row.
CREATE TABLE alliance_treasury (
  alliance_id TEXT PRIMARY KEY,
  donation_points INTEGER NOT NULL DEFAULT 0
);

-- One row per building kind per alliance (each kind is built once). `donated` is JSON of the Resources donated so far.
-- `status` is 'building' or 'done'; `completed_at` is set with 'done'. A spot is claimed once per server (first claim wins).
CREATE TABLE alliance_buildings (
  alliance_id TEXT NOT NULL,
  server TEXT NOT NULL,
  building TEXT NOT NULL,
  x INTEGER NOT NULL,
  y INTEGER NOT NULL,
  status TEXT NOT NULL CHECK (status IN ('building', 'done')),
  donated TEXT NOT NULL,
  workers INTEGER NOT NULL DEFAULT 0,
  started_at INTEGER NOT NULL,
  completed_at INTEGER,
  PRIMARY KEY (alliance_id, building),
  UNIQUE (server, x, y)
);

-- Worker troops sent by one member to one build. The troops left the member's base at `depart_at`; they count as worker
-- strength from `arrive_at` (`delivered` = 1 then). When the build completes, or the build is lost, the troops go back to
-- the base and the row is deleted.
CREATE TABLE alliance_worker_marches (
  id TEXT PRIMARY KEY,
  alliance_id TEXT NOT NULL,
  building TEXT NOT NULL,
  account_id TEXT NOT NULL,
  troop TEXT NOT NULL,
  count INTEGER NOT NULL CHECK (count > 0),
  depart_at INTEGER NOT NULL,
  arrive_at INTEGER NOT NULL,
  delivered INTEGER NOT NULL DEFAULT 0 CHECK (delivered IN (0, 1))
);
CREATE INDEX alliance_worker_marches_alliance ON alliance_worker_marches(alliance_id, arrive_at);
CREATE INDEX alliance_worker_marches_account ON alliance_worker_marches(account_id);
