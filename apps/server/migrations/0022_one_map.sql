-- One world map whose regions belong to three lands (GDD §2.4): `server` is the world again, `land` the land the camp's tile lies in. Null until
-- the map is next looked at: then the land it came from.
ALTER TABLE accounts ADD COLUMN land TEXT;
-- Camps that stood here before the map had three lands pay no price for a land they never chose, until they move.
UPDATE accounts SET shelter_until = 9000000000000000 WHERE server LIKE 'algeria-%';
