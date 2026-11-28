/**
 * Troop types of the liberation era: infantry only, for historical accuracy (docs: era plan, phase 1).
 * Kept as a list so a later era can add its own types without reshaping `Troops`.
 */
export const TROOP_IDS = ["infantry"] as const;

export type TroopId = (typeof TROOP_IDS)[number];

/** Troops that fight. Every type does in this era. */
export const COMBAT_TROOP_IDS = ["infantry"] as const satisfies readonly TroopId[];

export type CombatTroopId = (typeof COMBAT_TROOP_IDS)[number];

/** Troop types that existed before the infantry-only change. Saved data holding them is folded into infantry. */
export const LEGACY_TROOP_IDS = ["scouts", "heavy", "porters"] as const;
