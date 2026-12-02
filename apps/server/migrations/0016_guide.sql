-- The guided opening (rules: guide.ts). The guide's stage and collected loot live on the base row, so one
-- compare-and-set on `version` saves a guide step with the base it changed. Accounts that exist already have finished
-- the opening: the default is "done", and new bases are written with the opening's first stage.
ALTER TABLE bases ADD COLUMN guide TEXT NOT NULL DEFAULT '{"stage":"done","loot":[]}';
