/**
 * Every troop type. The liberation era trains infantry only, for historical accuracy; the modern era adds snipers and
 * tanks (docs/era-plan.md, batch A). Which era trains what is `ERA_TROOPS`. Order matters: battles draw one random
 * number per type in this order, so new types go at the end.
 */
export const TROOP_IDS = ["infantry", "sniper", "tank"] as const;

export type TroopId = (typeof TROOP_IDS)[number];

/** Troops that fight. Every type does for now; the modern era's trucks, when they come, will not. */
export const COMBAT_TROOP_IDS = ["infantry", "sniper", "tank"] as const satisfies readonly TroopId[];

export type CombatTroopId = (typeof COMBAT_TROOP_IDS)[number];

/** Troop types that existed before the infantry-only change. Saved data holding them is folded into infantry. */
export const LEGACY_TROOP_IDS = ["scouts", "heavy", "porters"] as const;
