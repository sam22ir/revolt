/**
 * Lantern posts (GDD §4.7): the one kind an alliance builds many of. Each is a place of its own in the chain, so each has its own id.
 */
export const LANTERN_IDS = [
  "lantern_1", "lantern_2", "lantern_3", "lantern_4", "lantern_5", "lantern_6", "lantern_7", "lantern_8",
  "lantern_9", "lantern_10", "lantern_11", "lantern_12", "lantern_13", "lantern_14", "lantern_15",
] as const;
export type LanternId = (typeof LANTERN_IDS)[number];
export const isLantern = (v: unknown): v is LanternId => LANTERN_IDS.some((id) => id === v);

/** Alliance building types (GDD §4.7, alliance design). Era 1 types first, modern-era types after. */
export const ALLIANCE_BUILDING_IDS = ["field_hospital", "command_post", "training_camp", "shared_store", "lookout_tower", "academy", "radio_tower", "supply_depot", ...LANTERN_IDS] as const;

export type AllianceBuildingId = (typeof ALLIANCE_BUILDING_IDS)[number];

export const isAllianceBuildingId = (v: unknown): v is AllianceBuildingId =>
  ALLIANCE_BUILDING_IDS.some((id) => id === v);
