/**
 * Every troop type. The liberation era trains infantry only, for historical accuracy; the modern era adds snipers and tanks
 * (data/eras.ts says which era trains what; era plan, phase 6).
 */
export const TROOP_IDS = ["infantry", "sniper", "tank", "truck"] as const;

export type TroopId = (typeof TROOP_IDS)[number];

/** Troops that fight. Trucks are logistics: they carry loot on marches and take hits with the column, but deal none. */
export const COMBAT_TROOP_IDS = ["infantry", "sniper", "tank"] as const satisfies readonly TroopId[];

export type CombatTroopId = (typeof COMBAT_TROOP_IDS)[number];

/** Troop types that existed before the infantry-only change. Saved data holding them is folded into infantry. */
export const LEGACY_TROOP_IDS = ["scouts", "heavy", "porters"] as const;
