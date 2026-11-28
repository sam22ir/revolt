-- Colonial zones an alliance captured (alliance design, step 4): the region whose stronghold its rally cleared. The zone
-- joins the alliance's territory around the stronghold tile (x, y). The map is the source of truth for liberations; this
-- table is the territory the Worker reads. A zone returned to the Iron Crown (HQ move cut it off, or the alliance ended)
-- loses its row in the same write that closes the liberation.
CREATE TABLE alliance_zones (
  server TEXT NOT NULL,
  region INTEGER NOT NULL,
  alliance_id TEXT NOT NULL,
  x INTEGER NOT NULL,
  y INTEGER NOT NULL,
  captured_at INTEGER NOT NULL,
  PRIMARY KEY (server, region)
);
CREATE INDEX alliance_zones_alliance ON alliance_zones(alliance_id);
