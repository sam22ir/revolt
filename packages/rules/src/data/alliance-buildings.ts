import type { AllianceBuildingId } from "../alliance-building-id.ts";
import type { EraId } from "../era-id.ts";
import { ZERO_RESOURCES, type Resources } from "../resources.ts";
import type { TroopId } from "../troop-id.ts";

/**
 * Alliance buildings (GDD §4.7). Placeholder balance for the alliance build step 1: no server, no Godot yet.
 * Each building is built once per alliance and cannot be upgraded.
 */
export interface AllianceBuildingDef {
  /** The era that offers this building. */
  readonly era: EraId;
  /** Resources members must donate before workers can be sent. */
  readonly donation: Resources;
  /** Total worker strength needed (units of the era's worker troop, see ALLIANCE_WORKER_TROOP). */
  readonly workers: number;
  /** Territory radius in tiles that the finished building projects. */
  readonly radius: number;
  /** Effect numbers, keyed by name. Read by the rules that use them (healing, rallies, training, reveal, supply). */
  readonly effect: Readonly<Record<string, number>>;
}

export const ALLIANCE_BUILDINGS: Readonly<Record<AllianceBuildingId, AllianceBuildingDef>> = {
  field_hospital: {
    era: "liberation",
    donation: { ...ZERO_RESOURCES, food: 300, materiel: 200, funds: 200, support: 0 },
    workers: 40,
    radius: 3,
    // Extra share of wounded healed after a battle.
    effect: { healShare: 0.2 },
  },
  command_post: {
    era: "liberation",
    donation: { ...ZERO_RESOURCES, food: 500, materiel: 400, funds: 400, support: 50 },
    workers: 80,
    radius: 4,
    // Extra troops a rally may take, and the share cut from the rally's gather time.
    effect: { riderCapBonus: 2, gatherTimeShare: 0.2 },
  },
  training_camp: {
    era: "liberation",
    donation: { ...ZERO_RESOURCES, food: 250, materiel: 300, funds: 250, support: 0 },
    workers: 50,
    radius: 3,
    // Share added to training speed for members in range.
    effect: { trainSpeedBonus: 0.1 },
  },
  radio_tower: {
    era: "modern",
    donation: { ...ZERO_RESOURCES, food: 600, materiel: 800, funds: 900, support: 100 },
    workers: 60,
    radius: 4,
    // Tiles around the tower where Ash Legion movements are shown.
    effect: { revealRadius: 10 },
  },
  supply_depot: {
    era: "modern",
    donation: { ...ZERO_RESOURCES, food: 800, materiel: 600, funds: 500, support: 0 },
    workers: 90,
    radius: 4,
    // Share of shared water and fuel the alliance can draw from the depot.
    effect: { supplyShare: 0.1 },
  },
};

/** The troop that carries worker strength in each era. Colonial members march infantry; modern members send trucks. */
export const ALLIANCE_WORKER_TROOP: Readonly<Record<EraId, TroopId>> = {
  liberation: "infantry",
  modern: "truck",
};

/**
 * Alliance levels. Row `i` is level `i + 1`. `donationPoints` is the total the alliance needs to reach that level;
 * `slots` caps the buildings the alliance may have; `hqRadius` is the territory the HQ projects.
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
