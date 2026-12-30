/** Alliance building types (GDD §4.7, alliance design). Era 1 types first, modern-era types after. */
export const ALLIANCE_BUILDING_IDS = ["field_hospital", "command_post", "training_camp", "shared_store", "lookout_tower", "radio_tower", "supply_depot"] as const;

export type AllianceBuildingId = (typeof ALLIANCE_BUILDING_IDS)[number];

export const isAllianceBuildingId = (v: unknown): v is AllianceBuildingId =>
  ALLIANCE_BUILDING_IDS.some((id) => id === v);
