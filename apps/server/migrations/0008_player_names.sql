-- Players pick their public name (it replaces the random handle in place, so every view that shows `handle` shows it).
-- `handle_key` is the uniqueness check, `playerNameKey` of the handle (case, accents and interchangeable Arabic letters
-- folded); the random handles are ASCII, so their key is their lower case. `name_changed_at` is null until the player
-- first chooses a name.
ALTER TABLE accounts ADD COLUMN handle_key TEXT;
ALTER TABLE accounts ADD COLUMN name_changed_at INTEGER;
UPDATE accounts SET handle_key = lower(handle) WHERE handle_key IS NULL;
DROP INDEX accounts_handle;
CREATE UNIQUE INDEX accounts_handle_key ON accounts(server, handle_key);
