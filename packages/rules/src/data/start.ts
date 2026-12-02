import type { BuildingId } from "../building-id.ts";
import type { Resources } from "../resources.ts";
import { ZERO_RESOURCES } from "../resources.ts";
import { ZERO_TROOPS, type Troops } from "../troops.ts";

/**
 * A brand-new base (GDD §4.11): the HQ is a house and every building is a plot (level 0), the stores are empty and there
 * are no troops. The guided opening earns each step.
 */
const EMPTY_LEVELS = Object.fromEntries(
  ["hq", "farm", "armory", "treasury", "barracks", "hero_hall", "watchtower", "infirmary", "academy", "well", "oil_depot"].map((id) => [id, 0]),
) as Record<BuildingId, number>;
export const NEW_BASE_LEVELS: Readonly<Record<BuildingId, number>> = EMPTY_LEVELS;
export const NEW_BASE_RESOURCES: Resources = ZERO_RESOURCES;
export const NEW_BASE_TROOPS: Troops = ZERO_TROOPS;

/**
 * The developed start: a built base with starting stores and troops. Used by tests that need a built base and by
 * imported saves' defaults (migrate-state). Not given to new accounts.
 */
export const DEVELOPED_RESOURCES: Resources = { food: 500, materiel: 500, funds: 500, support: 0, water: 0, fuel: 0 };

export const DEVELOPED_LEVELS: Readonly<Record<BuildingId, number>> = {
  hq: 1,
  farm: 1,
  armory: 1,
  treasury: 1,
  barracks: 1,
  hero_hall: 1,
  watchtower: 1,
  infirmary: 1,
  academy: 1,
  well: 1,
  oil_depot: 1,
};

/** A small developed force so the first march needs no wait. Placeholder. */
export const DEVELOPED_TROOPS: Troops = { ...ZERO_TROOPS, infantry: 10 };
