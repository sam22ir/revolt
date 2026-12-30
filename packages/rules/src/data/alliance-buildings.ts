import type { AllianceBuildingId } from "../alliance-building-id.ts";
import type { PerkStat } from "../alliance-perks.ts";
import type { EraId } from "../era-id.ts";
import { ZERO_RESOURCES, type Resources } from "../resources.ts";
import type { TroopId } from "../troop-id.ts";

/**
 * Alliance buildings (GDD §4.7). Each kind stands once in an alliance's village and can be raised to ALLIANCE_BUILDING_MAX_LEVEL.
 * What it gives reaches every member, wherever their camp is. Every number is a placeholder.
 */
export interface AllianceBuildingDef {
  /** The era that offers this building. */
  readonly era: EraId;
  /** Resources members must donate for level 1, before workers can be sent. */
  readonly donation: Resources;
  /** Total worker strength level 1 needs (units of the era's worker troop, see ALLIANCE_WORKER_TROOP). */
  readonly workers: number;
  /** Territory radius in tiles that the finished building projects. */
  readonly radius: number;
  /** What every member gets, and how much of it at levels 1, 2, 3, ... */
  readonly perk: { readonly stat: PerkStat; readonly values: readonly number[] };
}

export const ALLIANCE_BUILDING_MAX_LEVEL = 5;

/** What each level costs, against level 1: the donation, and the workers. */
export const ALLIANCE_BUILDING_COST_GROWTH: readonly number[] = [1, 2, 3.5, 5.5, 8];
export const ALLIANCE_BUILDING_WORKER_GROWTH: readonly number[] = [1, 1.5, 2, 2.5, 3];

/** How long the workers build once all of them are there, for level 1, 2, 3, ... */
export const ALLIANCE_BUILD_MS: readonly number[] = [5, 10, 20, 40, 60].map((minutes) => minutes * 60_000);

export const ALLIANCE_BUILDINGS: Readonly<Record<AllianceBuildingId, AllianceBuildingDef>> = {
  field_hospital: {
    era: "liberation",
    donation: { ...ZERO_RESOURCES, food: 300, materiel: 200, funds: 200, support: 0 },
    workers: 40,
    radius: 3,
    perk: { stat: "heal_time", values: [0.2, 0.25, 0.3, 0.35, 0.4] },
  },
  command_post: {
    era: "liberation",
    donation: { ...ZERO_RESOURCES, food: 500, materiel: 400, funds: 400, support: 50 },
    workers: 80,
    radius: 4,
    perk: { stat: "rally_force", values: [0.06, 0.09, 0.12, 0.15, 0.2] },
  },
  training_camp: {
    era: "liberation",
    donation: { ...ZERO_RESOURCES, food: 250, materiel: 300, funds: 250, support: 0 },
    workers: 50,
    radius: 3,
    perk: { stat: "train_time", values: [0.1, 0.14, 0.18, 0.22, 0.26] },
  },
  shared_store: {
    era: "liberation",
    donation: { ...ZERO_RESOURCES, food: 400, materiel: 350, funds: 250, support: 0 },
    workers: 60,
    radius: 3,
    perk: { stat: "storage", values: [0.1, 0.15, 0.2, 0.25, 0.3] },
  },
  lookout_tower: {
    era: "liberation",
    donation: { ...ZERO_RESOURCES, food: 200, materiel: 400, funds: 300, support: 20 },
    workers: 50,
    radius: 4,
    perk: { stat: "defence", values: [0.15, 0.22, 0.3, 0.38, 0.5] },
  },
  radio_tower: {
    era: "modern",
    donation: { ...ZERO_RESOURCES, food: 600, materiel: 800, funds: 900, support: 100 },
    workers: 60,
    radius: 4,
    perk: { stat: "forecast_levels", values: [1, 1, 2, 2, 3] },
  },
  supply_depot: {
    era: "modern",
    donation: { ...ZERO_RESOURCES, food: 800, materiel: 600, funds: 500, support: 0 },
    workers: 90,
    radius: 4,
    perk: { stat: "carry", values: [0.1, 0.14, 0.18, 0.22, 0.26] },
  },
};

/** The troop that carries worker strength in each era. Colonial members march infantry; modern members send trucks. */
export const ALLIANCE_WORKER_TROOP: Readonly<Record<EraId, TroopId>> = {
  liberation: "infantry",
  modern: "truck",
};

/**
 * Alliance levels. Row `i` is level `i + 1`. `donationPoints` is the total the alliance needs to reach that level;
 * `slots` caps the buildings the alliance may have; `hqRadius` is the territory the HQ projects. A building is never raised above
 * the alliance's own level.
 */
export interface AllianceLevelDef {
  readonly slots: number;
  readonly donationPoints: number;
  readonly hqRadius: number;
}

export const ALLIANCE_LEVELS: readonly AllianceLevelDef[] = [
  { slots: 1, donationPoints: 0, hqRadius: 5 },
  { slots: 2, donationPoints: 1000, hqRadius: 6 },
  { slots: 3, donationPoints: 3000, hqRadius: 6 },
  { slots: 4, donationPoints: 7000, hqRadius: 7 },
  { slots: 5, donationPoints: 12000, hqRadius: 7 },
];

export const ALLIANCE_MAX_LEVEL = ALLIANCE_LEVELS.length;
