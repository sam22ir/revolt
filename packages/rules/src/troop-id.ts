/**
 * Every troop type. The liberation era has three kinds of fighters (GDD §4.3): mountain fighters (`infantry`, the first), scouts and
 * saboteurs; the modern era has its own (data/eras.ts says which era trains what; era plan, phase 6).
 */
export const TROOP_IDS = ["infantry", "scout", "saboteur", "sniper", "tank", "truck"] as const;

export type TroopId = (typeof TROOP_IDS)[number];

/** Troops that fight. Trucks are logistics: they carry loot on marches and take hits with the column, but deal none. */
export const COMBAT_TROOP_IDS = ["infantry", "sniper", "tank", "scout", "saboteur"] as const satisfies readonly TroopId[];

export type CombatTroopId = (typeof COMBAT_TROOP_IDS)[number];

/** The fighters of the liberation era. What strengthens the mountain fighters (heroes, lessons) strengthens all three. */
export const FIGHTER_IDS = ["infantry", "scout", "saboteur"] as const satisfies readonly TroopId[];

/** Troop types that existed before the infantry-only change. Saved data holding them is folded into infantry. */
export const LEGACY_TROOP_IDS = ["scouts", "heavy", "porters"] as const;
