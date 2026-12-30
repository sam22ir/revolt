-- One world, three lands (GDD §2.4). `server` says on which map the camp stands now ("<land>-<world>"); `home` is the land the player
-- chose at the start, for good. They were always the same until camps could sail.
ALTER TABLE accounts ADD COLUMN home TEXT;
UPDATE accounts SET home = CASE WHEN server LIKE 'preview-%' THEN substr(server, 9, instr(substr(server, 9), '-') - 1) ELSE substr(server, 1, instr(server, '-') - 1) END;
-- Until when a camp abroad counts as sheltered by its alliance's ground, and when it last changed land or moved to its alliance.
ALTER TABLE accounts ADD COLUMN shelter_until INTEGER NOT NULL DEFAULT 0;
ALTER TABLE accounts ADD COLUMN land_moved_at INTEGER;
