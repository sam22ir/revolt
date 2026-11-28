import type { BuildingId } from "../building-id.ts";
import type { Resources } from "../resources.ts";
import { ZERO_TROOPS, type Troops } from "../troops.ts";

export const START_RESOURCES: Resources = { food: 500, materiel: 500, funds: 500, support: 0, water: 0, fuel: 0 };

export const START_LEVELS: Readonly<Record<BuildingId, number>> = {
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

/** A small starting force so the first march needs no wait. Placeholder. */
export const START_TROOPS: Troops = { ...ZERO_TROOPS, infantry: 10 };
