import { ASSAULT_DAMAGE, ASSAULT_LOST, ASSAULT_WOUNDED, CAPITAL_REGION_CAP, CAPITAL_REGION_SHARE } from "../data/season.ts";
import { GEAR_EFFECT, GEAR_MERGE, GEAR_SLOTS, MAX_GEAR_GRADE } from "../data/gear.ts";
import { ABROAD_HEAL, ABROAD_MARCH, ABROAD_PRODUCTION, EXPEDITION_COST_PER_LEVEL, EXPEDITION_MIN_HQ, EXPEDITION_ROOM_PER_LEVEL, EXPEDITION_TRIP_MS, LAND_MOVE_COST_PER_LEVEL, LAND_MOVE_REST_MS, REGION_LANDS } from "../data/lands.ts";
import { BACKGROUND_IDS } from "../background.ts";
/**
 * Plain-data export for the Godot client, which cannot import this package.
 * Pure: builds JSON-able objects; `scripts/export-godot.mjs` writes them to `apps/godot/data/`
 * and a test fails when the committed files are stale.
 */
import { accrue, productionPerHour, storageCap } from "../production.ts";
import { ERA_TROOPS } from "../data/eras.ts";
import { LIBERATION_BONUS_CAP, LIBERATION_BONUS_PER_REGION } from "../data/liberation.ts";
import { NAME_CHANGE_COOLDOWN_MS, PLAYER_NAME_MAX, PLAYER_NAME_MIN } from "../data/player-name.ts";
import { liberatedCount, productionMultiplier, type Liberation, type World } from "../liberation.ts";
import { ZERO_TROOPS } from "../troops.ts";
import { neededFighters } from "../best-march.ts";
import { npcLevel } from "../npc-battle.ts";
import { tacticModifier } from "../tactics.ts";
import type { BaseState } from "../base-state.ts";
import { createBaseState } from "../base-state.ts";
import { checkUpgrade, nextLevelQuote } from "../upgrade.ts";
import { BUILDING_IDS, type BuildingId } from "../building-id.ts";
import { BUILDINGS, MAX_BUILDING_LEVEL } from "../data/buildings.ts";
import { COSMETIC_IDS } from "../data/cosmetics.ts";
import { EVENTS } from "../data/events.ts";
import { HERO_STATS, HEROES } from "../data/heroes.ts";
import {
  HERO_DRAW_COST,
  HERO_DRAW_MIN_HALL,
  HERO_DRAW_ODDS,
  HERO_LEVEL_EFFECT_STEP,
  HERO_LEVELS_PER_HALL_LEVEL,
  HERO_MIN_DAMAGE_TAKEN,
  HERO_SHARDS_PER_LEVEL,
  MAX_HERO_LEVEL,
  PITY_DRAWS,
  SHARDS_PER_DUPLICATE,
} from "../data/hero-progression.ts";
import { HEROES_BY_BACKGROUND } from "../hero-id.ts";
import { MAX_DEPUTIES } from "../hero-loadout.ts";
import { ALLIANCE_RANKS, canPerform } from "../alliance.ts";
import { HELP_REDUCTION_MS, HELP_SHARE, MAX_HELPS_PER_REQUEST, RALLY_GATHER_OPTIONS_MS, RALLY_SPEED } from "../data/alliance.ts";
import { ALLIANCE_BUILDING_SPAN, HQ_SPAN } from "../alliance-footprint.ts";
import { ALLIANCE_BUILD_MS, ALLIANCE_BUILDING_COST_GROWTH, ALLIANCE_CREW_MAX, ALLIANCE_BUILDING_MAX_LEVEL, ALLIANCE_BUILDING_WORKER_GROWTH, ALLIANCE_BUILDINGS, ALLIANCE_LEVELS, ALLIANCE_WORKER_TROOP } from "../data/alliance-buildings.ts";
import { BUILD_CLEARANCE, LANTERN_SPACING } from "../alliance-build.ts";
import { NPC_SIZE_FROM, SIGHT_SPAN, SITE_SPAN, TENTS_SPAN, VILLAGE_SPAN } from "../data/footprints.ts";
import { npcSpan } from "../map-footprint.ts";
import { LANTERN_WATCH_RADIUS } from "../data/lanterns.ts";
import { SHOP, SHOP_OFFER_IDS, SPARKS_PER_GIVE } from "../data/alliance-shop.ts";
import { ALLIANCE_LESSON_IDS, ALLIANCE_LESSON_LEVELS, ALLIANCE_LESSONS, GIVE_ALLIANCE_POINTS, GIVE_COST_PER_LEVEL, GIVE_POINTS, GIVES_PER_DAY, FIRST_LESSON_BONUS, LESSON_LEVEL_WITHOUT_ACADEMY } from "../data/alliance-lessons.ts";
import { CHESTS_PER_DAY, COMPANIONS_MAX, COMPANIONS_UP_TO, GUARD_STAY_MS, GUARDS_PER_CAMP, SEND_PER_LEVEL, TAKE_PER_LEVEL } from "../data/alliance-aid.ts";
import { SENDABLE } from "../alliance-aid.ts";
import { BUILD_SPACING } from "../alliance-build.ts";
import { ALLIANCE_BUILDING_IDS } from "../alliance-building-id.ts";
import { DEFAULT_BACKGROUND } from "../background.ts";
import { SITE_KINDS, SITE_LEVELS, SITE_MAX_HARVEST_MS, SITE_RATE_PER_HOUR, SITE_RESOURCE } from "../data/sites.ts";
import { landOfRegion } from "../lands.ts";
import { BASE_EDGE_MARGIN, BASE_MOUNTAIN_CLEARANCE, BASE_SPAN, BASE_WATER_CLEARANCE, MAP_SIZE, STRONGHOLD_SPAN, MARCH_PLACES_FROM_HQ, MARCH_RESCUE_GRACE_MS, MAX_MARCHES, NPC_COUNT_BY_LEVEL, PLACEMENT_SPACING, REGION_CELL } from "../data/map.ts";
import { hash32 } from "../rng.ts";
import { regionAt, regionSite } from "../regions.ts";
import { baseSiteOk } from "../base-site.ts";
import { ZONE_CARRY_MULTIPLIER, ZONE_CLEARANCE, ZONE_MAX_HARVEST_MS } from "../data/zones.ts";
import { dryGround } from "../water.ts";
import { zonesOf } from "../zones.ts";
import { terrainAt, valueNoise, type TerrainId } from "../terrain.ts";
import { MAX_TARGET_LEVEL, NPC_LEVELS, NPC_RESPAWN_MS } from "../data/npcs.ts";
import { SECOND_BUILDER_HQ } from "../data/builders.ts";
import { CAMP_LOOK_FROM } from "../camp-look.ts";
import { ITEM_IDS, ITEMS, MARCH_ITEM, MARCH_ITEM_SHARE, SPEED_WORKS_ON } from "../data/items.ts";
import { CRATE_EVERY_MS, CRATES, DAILY_GIFTS, thanksFor, WELCOME_PARCEL } from "../data/gifts.ts";
import { FRIEND_FROM, NEIGHBOUR_ALLIES, STANDING_FROM } from "../data/neighbours.ts";
import { bestItems } from "../items.ts";
import { KIND_AGAINST, NIGHT_WAIT_MS, POSTURE_WEIGHTS, POSTURES, TACTIC_EFFECT, TACTIC_MATCH, TACTICS } from "../data/tactics.ts";
import { TALES } from "../data/tales.ts";
import { SWEEP_MIN_HQ, SWEEP_MOVED_CALM_MS, SWEEP_WARNING_MS, SWEEP_WARNING_PER_TOWER_MS } from "../data/sweeps.ts";
import { SWEEP_CHOICES } from "../sweep-state.ts";
import { PASS_TIERS, PASS_TIER_COUNT, PASS_XP_PER_TIER } from "../data/battle-pass.ts";
import { DEVELOPED_LEVELS, DEVELOPED_RESOURCES, DEVELOPED_TROOPS, NEW_BASE_LEVELS, NEW_BASE_RESOURCES, NEW_BASE_TROOPS } from "../data/start.ts";
import { STORAGE_CAPS } from "../data/storage.ts";
import { PRODUCTS } from "../data/store.ts";
import { STORY } from "../data/story.ts";
import { COUNTER_BONUS, HEAL_BATCH_PER_LEVEL, HEAL_COST_SHARE, HEAL_TIME_SHARE, LOST_SHARE, MAX_BATTLE_ROUNDS, TRAINING_BATCH_PER_LEVEL, TROOPS } from "../data/troops.ts";
import { checkHealing, healingQuote, planHealing } from "../healing.ts";
import { FORECAST_CHANCE_LEVEL, FORECAST_LOSSES_LEVEL } from "../data/watchtower.ts";
import { CARE_COST, CARE_INFIRMARY_LEVEL, LABOR_MS, LABOR_TROOPS, LESSON_IDS, LESSONS, NEED_FOOD, NEED_FUNDS, PROTECTION_RADIUS, TRUST_DECAY_PER_DAY, TRUST_LEVELS, TRUST_MAX, VILLAGE_KINDS } from "../data/villages.ts";
import { ACADEMY_LEVEL_FOR, STUDY_COST, STUDY_MS } from "../data/academy.ts";
import { RESOURCE_IDS } from "../resource-id.ts";
import { COMBAT_TROOP_IDS, TROOP_IDS } from "../troop-id.ts";
import type { Resources } from "../resources.ts";

/** Everything the client displays from balance tables. Keyed by mechanical id. */
export const buildGodotBalance = (): unknown => ({
  resourceIds: [...RESOURCE_IDS],
  buildingIds: [...BUILDING_IDS],
  troopIds: [...TROOP_IDS],
  combatTroopIds: [...COMBAT_TROOP_IDS],
  cosmeticIds: [...COSMETIC_IDS],
  maxBuildingLevel: MAX_BUILDING_LEVEL,
  eraTroops: ERA_TROOPS,
  liberation: { bonusPerRegion: LIBERATION_BONUS_PER_REGION, bonusCap: LIBERATION_BONUS_CAP },
  buildings: BUILDINGS,
  storageCaps: STORAGE_CAPS,
  start: { levels: DEVELOPED_LEVELS, resources: DEVELOPED_RESOURCES, troops: DEVELOPED_TROOPS },
  newBase: { levels: NEW_BASE_LEVELS, resources: NEW_BASE_RESOURCES, troops: NEW_BASE_TROOPS },
  troops: TROOPS,
  trainingBatchPerLevel: TRAINING_BATCH_PER_LEVEL,
  healing: { batchPerLevel: HEAL_BATCH_PER_LEVEL, costShare: HEAL_COST_SHARE, timeShare: HEAL_TIME_SHARE },
  forecast: { lossesLevel: FORECAST_LOSSES_LEVEL, chanceLevel: FORECAST_CHANCE_LEVEL },
  villages: { kinds: [...VILLAGE_KINDS], trustLevels: [...TRUST_LEVELS], trustMax: TRUST_MAX, trustDecayPerDay: TRUST_DECAY_PER_DAY, protectionRadius: PROTECTION_RADIUS, laborTroops: LABOR_TROOPS, laborMs: LABOR_MS, needFoodPerLevel: NEED_FOOD(0), needFundsPerLevel: NEED_FUNDS(0), careInfirmaryLevel: CARE_INFIRMARY_LEVEL, careCost: CARE_COST },
  lessons: LESSONS,
  lessonIds: [...LESSON_IDS],
  study: { cost: STUDY_COST, ms: STUDY_MS, academyLevel: ACADEMY_LEVEL_FOR },
  battle: { counterBonus: COUNTER_BONUS, lostShare: LOST_SHARE, maxRounds: MAX_BATTLE_ROUNDS },
  heroes: HEROES,
  heroesByBackground: HEROES_BY_BACKGROUND,
  defaultBackground: DEFAULT_BACKGROUND,
  heroProgression: {
    maxLevel: MAX_HERO_LEVEL,
    levelsPerHallLevel: HERO_LEVELS_PER_HALL_LEVEL,
    shardsPerLevel: HERO_SHARDS_PER_LEVEL,
    levelEffectStep: HERO_LEVEL_EFFECT_STEP,
    minDamageTaken: HERO_MIN_DAMAGE_TAKEN,
    maxDeputies: MAX_DEPUTIES,
    shardsPerDuplicate: SHARDS_PER_DUPLICATE,
    drawMinHall: HERO_DRAW_MIN_HALL,
    drawCost: HERO_DRAW_COST,
    drawOdds: HERO_DRAW_ODDS,
    pityDraws: PITY_DRAWS,
  },
  hqRanks: ALLIANCE_RANKS.filter((r) => canPerform(r, "set_hq")),
  rally: { gatherOptionsMs: [...RALLY_GATHER_OPTIONS_MS], speed: RALLY_SPEED, startRanks: ALLIANCE_RANKS.filter((r) => canPerform(r, "start_rally")) },
  allianceBuildingIds: [...ALLIANCE_BUILDING_IDS],
  allianceBuildings: ALLIANCE_BUILDINGS,
  allianceBuildSpacing: BUILD_SPACING,
  allianceBuildClearance: BUILD_CLEARANCE,
  allianceBuildingGrowth: { maxLevel: ALLIANCE_BUILDING_MAX_LEVEL, cost: ALLIANCE_BUILDING_COST_GROWTH, workers: ALLIANCE_BUILDING_WORKER_GROWTH, crewMax: ALLIANCE_CREW_MAX, ms: ALLIANCE_BUILD_MS },
  allianceLessonIds: [...ALLIANCE_LESSON_IDS],
  allianceLessons: ALLIANCE_LESSONS,
  allianceLessonLevels: ALLIANCE_LESSON_LEVELS,
  allianceLessonFree: LESSON_LEVEL_WITHOUT_ACADEMY,
  allianceFirstBonus: FIRST_LESSON_BONUS,
  lantern: { spacing: LANTERN_SPACING, watchRadius: LANTERN_WATCH_RADIUS, sparksPerGive: SPARKS_PER_GIVE },
  allianceShop: SHOP,
  allianceShopIds: [...SHOP_OFFER_IDS],
  allianceGive: { perDay: GIVES_PER_DAY, points: GIVE_POINTS, alliancePoints: GIVE_ALLIANCE_POINTS, costPerLevel: GIVE_COST_PER_LEVEL },
  allianceAid: {
    sendable: [...SENDABLE], sendPerLevel: SEND_PER_LEVEL, takePerLevel: TAKE_PER_LEVEL, guardStayMs: GUARD_STAY_MS, guardsPerCamp: GUARDS_PER_CAMP,
    chestsPerDay: CHESTS_PER_DAY, companionsUpTo: COMPANIONS_UP_TO, companionsMax: COMPANIONS_MAX,
  },
  help: { reductionMs: HELP_REDUCTION_MS, share: HELP_SHARE, max: MAX_HELPS_PER_REQUEST },
  allianceLevels: ALLIANCE_LEVELS,
  allianceWorkerTroop: ALLIANCE_WORKER_TROOP,
  npcLevels: NPC_LEVELS,
  maxTargetLevel: MAX_TARGET_LEVEL,
  secondBuilderHq: SECOND_BUILDER_HQ,
  npcRespawnMs: NPC_RESPAWN_MS,
  map: {
    size: MAP_SIZE,
    regionCell: REGION_CELL,
    marchRescueGraceMs: MARCH_RESCUE_GRACE_MS,
    maxMarches: MAX_MARCHES,
    marchPlacesFromHq: [...MARCH_PLACES_FROM_HQ],
    hqSpan: HQ_SPAN,
    allianceBuildingSpan: ALLIANCE_BUILDING_SPAN,
    npcCountByLevel: NPC_COUNT_BY_LEVEL,
    placementSpacing: PLACEMENT_SPACING,
    baseEdgeMargin: BASE_EDGE_MARGIN,
    baseMountainClearance: BASE_MOUNTAIN_CLEARANCE,
    baseWaterClearance: BASE_WATER_CLEARANCE,
    baseSpan: BASE_SPAN,
    spans: { tents: TENTS_SPAN, village: VILLAGE_SPAN, site: SITE_SPAN, sight: SIGHT_SPAN },
    npcSpans: NPC_LEVELS.map((d) => npcSpan(d.level)),
    npcSizeFrom: [...NPC_SIZE_FROM],
    strongholdSpan: STRONGHOLD_SPAN,
    zoneClearance: ZONE_CLEARANCE,
    campLookFrom: CAMP_LOOK_FROM,
  },
  season: { damage: ASSAULT_DAMAGE, wounded: ASSAULT_WOUNDED, lost: ASSAULT_LOST, regionShare: CAPITAL_REGION_SHARE, regionCap: CAPITAL_REGION_CAP },
  gear: { slots: [...GEAR_SLOTS], effect: GEAR_EFFECT, merge: GEAR_MERGE, maxGrade: MAX_GEAR_GRADE },
  lands: { ids: [...BACKGROUND_IDS], production: ABROAD_PRODUCTION, march: ABROAD_MARCH, heal: ABROAD_HEAL, costPerLevel: LAND_MOVE_COST_PER_LEVEL, restMs: LAND_MOVE_REST_MS, expedition: { minHq: EXPEDITION_MIN_HQ, costPerLevel: EXPEDITION_COST_PER_LEVEL, roomPerLevel: EXPEDITION_ROOM_PER_LEVEL, tripMs: EXPEDITION_TRIP_MS }, regions: [...REGION_LANDS.join("")].map((_, id) => landOfRegion(id)) },
  playerName: { min: PLAYER_NAME_MIN, max: PLAYER_NAME_MAX, cooldownMs: NAME_CHANGE_COOLDOWN_MS },
  story: STORY,
  events: EVENTS,
  tactics: { ids: [...TACTICS], postures: [...POSTURES], postureWeights: POSTURE_WEIGHTS, match: TACTIC_MATCH, effect: TACTIC_EFFECT, kinds: KIND_AGAINST, nightWaitMs: NIGHT_WAIT_MS },
  items: { march: MARCH_ITEM, marchShare: MARCH_ITEM_SHARE, ids: [...ITEM_IDS], table: ITEMS, worksOn: SPEED_WORKS_ON },
  gifts: { daily: DAILY_GIFTS, crates: CRATES, crateEveryMs: CRATE_EVERY_MS, welcome: WELCOME_PARCEL },
  neighbours: { allies: NEIGHBOUR_ALLIES, standingFrom: [...STANDING_FROM], friendFrom: FRIEND_FROM, thanks: Array.from({ length: MAX_TARGET_LEVEL }, (_, i) => thanksFor(i + 1)) },
  heroStats: [...HERO_STATS],
  tales: TALES,
  sweeps: { minHq: SWEEP_MIN_HQ, choices: [...SWEEP_CHOICES], movedCalmMs: SWEEP_MOVED_CALM_MS, warnMs: SWEEP_WARNING_MS, warnPerTowerMs: SWEEP_WARNING_PER_TOWER_MS },
  passXpPerTier: PASS_XP_PER_TIER,
  passTierCount: PASS_TIER_COUNT,
  passTiers: PASS_TIERS,
  products: PRODUCTS,
  sites: {
    kinds: [...SITE_KINDS],
    levels: [...SITE_LEVELS],
    maxHarvestMs: SITE_MAX_HARVEST_MS,
    siteResource: SITE_RESOURCE,
    /** Per kind, keyed by level as a string (JSON object keys): units of the site's resource per hour on site. */
    ratePerHour: SITE_RATE_PER_HOUR,
    /** In a contested zone: troops carry this many times as much, and may stay this long. */
    zoneCarryMultiplier: ZONE_CARRY_MULTIPLIER,
    zoneMaxHarvestMs: ZONE_MAX_HARVEST_MS,
  },
});

const HOUR_MS = 3_600_000;
const t0 = 1_700_000_000_000;

const res = (food: number, materiel: number, funds: number, support: number): Resources => ({ food, materiel, funds, support, water: 0, fuel: 0 });

const levels = (hq: number, farm: number, armory: number, treasury: number): Record<BuildingId, number> => ({
  ...DEVELOPED_LEVELS,
  hq,
  farm,
  armory,
  treasury,
});

interface DisplayCase {
  readonly name: string;
  /** The slice of `BaseState` the display needs. */
  readonly state: Pick<BaseState, "resources" | "levels" | "lastUpdated">;
  readonly now: number;
  /** The server-wide liberations the snapshot carried. */
  readonly liberations?: readonly Liberation[];
}

const CASES: readonly DisplayCase[] = [
  { name: "fresh base, one hour", state: { resources: DEVELOPED_RESOURCES, levels: DEVELOPED_LEVELS, lastUpdated: t0 }, now: t0 + HOUR_MS },
  { name: "no time passed", state: { resources: DEVELOPED_RESOURCES, levels: DEVELOPED_LEVELS, lastUpdated: t0 }, now: t0 },
  { name: "time going backwards keeps the amounts", state: { resources: res(500, 400, 300, 20), levels: DEVELOPED_LEVELS, lastUpdated: t0 }, now: t0 - 5 * HOUR_MS },
  { name: "cap reached on one resource only", state: { resources: res(1990, 100, 100, 10), levels: DEVELOPED_LEVELS, lastUpdated: t0 }, now: t0 + 10 * HOUR_MS },
  { name: "amount above the cap is kept, never clamped down", state: { resources: res(9000, 2500, 2001, 400), levels: DEVELOPED_LEVELS, lastUpdated: t0 }, now: t0 + 3 * HOUR_MS },
  { name: "amount exactly at the cap", state: { resources: res(2000, 2000, 2000, 300), levels: DEVELOPED_LEVELS, lastUpdated: t0 }, now: t0 + HOUR_MS },
  { name: "ten years offline", state: { resources: res(0, 0, 0, 0), levels: levels(4, 3, 3, 3), lastUpdated: t0 }, now: t0 + 10 * 365 * 24 * HOUR_MS },
  { name: "mid levels, fractional hours", state: { resources: res(120.5, 80, 10, 3), levels: levels(5, 6, 4, 7), lastUpdated: t0 }, now: t0 + Math.round(2.37 * HOUR_MS) },
  { name: "max levels", state: { resources: res(1, 2, 3, 4), levels: levels(MAX_BUILDING_LEVEL, MAX_BUILDING_LEVEL, MAX_BUILDING_LEVEL, MAX_BUILDING_LEVEL), lastUpdated: t0 }, now: t0 + 7 * HOUR_MS },
  {
    name: "liberation held the whole span",
    state: { resources: res(0, 0, 0, 0), levels: levels(3, 3, 3, 3), lastUpdated: t0 },
    now: t0 + 2 * HOUR_MS,
    liberations: [{ region: 1, from: t0 - HOUR_MS, until: null }],
  },
  {
    name: "liberation starts mid-span",
    state: { resources: res(0, 0, 0, 0), levels: levels(3, 3, 3, 3), lastUpdated: t0 },
    now: t0 + 4 * HOUR_MS,
    liberations: [{ region: 1, from: t0 + HOUR_MS, until: null }, { region: 2, from: t0 + 3 * HOUR_MS, until: null }],
  },
  {
    name: "liberation ends mid-span",
    state: { resources: res(0, 0, 0, 0), levels: levels(3, 3, 3, 3), lastUpdated: t0 },
    now: t0 + 3 * HOUR_MS,
    liberations: [{ region: 1, from: t0 - HOUR_MS, until: t0 + HOUR_MS }],
  },
  {
    name: "time before lastUpdated is never paid retroactively",
    state: { resources: res(10, 10, 10, 1), levels: DEVELOPED_LEVELS, lastUpdated: t0 },
    now: t0 + HOUR_MS,
    liberations: [{ region: 5, from: t0 - 10 * HOUR_MS, until: t0 - 5 * HOUR_MS }],
  },
  {
    name: "same region liberated twice counts once",
    state: { resources: res(0, 0, 0, 0), levels: levels(3, 3, 3, 3), lastUpdated: t0 },
    now: t0 + HOUR_MS,
    liberations: [{ region: 7, from: t0 - 3 * HOUR_MS, until: t0 - HOUR_MS }, { region: 7, from: t0 - 2 * HOUR_MS, until: null }],
  },
  {
    name: "bonus capped at many regions",
    state: { resources: res(0, 0, 0, 0), levels: levels(6, 6, 6, 6), lastUpdated: t0 },
    now: t0 + HOUR_MS,
    liberations: Array.from({ length: 40 }, (_, i): Liberation => ({ region: i, from: t0 - HOUR_MS, until: null })),
  },
];

/**
 * Golden cases for the client's display math, computed by the real rules.
 * The GDScript test must reproduce `expected`, `baseRatePerHour`, `cap` and the multiplier from `balance.json`
 * and the case's `liberations` alone.
 */
/** Bags and jobs the client's "best choice" must fill as the rules do (bestItems). */
const BAGS: readonly (readonly [Parameters<typeof bestItems>[0], Parameters<typeof bestItems>[1], number])[] = [
  [{ any_60: 5, any_15: 5, any_5: 5, any_1: 9 }, "upgrade", 97 * 60_000],
  [{ any_60: 1 }, "upgrade", 600_000],
  [{ any_15: 1, build_15: 1 }, "upgrade2", 900_000],
  [{ any_5: 2, train_5: 4 }, "study", 3_600_000],
  [{ any_180: 1, heal_60: 2, heal_5: 3, any_1: 4 }, "healing", 7_561_000],
  [{ train_15: 3, any_480: 1 }, "training", 46 * 60_000],
  [{}, "study", 3_600_000],
];

export const buildGodotDisplayFixtures = (): unknown => ({
  /** Fighters a sure victory takes at each level with the plan that suits the target and no heroes: the map's danger rings estimate it. */
  needed: Array.from({ length: 16 }, (_, i) => i + 1).map((level) => ({ level, defenders: npcLevel(level)?.defenders.infantry ?? 0, needed: neededFighters(level, () => tacticModifier("ambush", "moving")) })),
  bestItems: BAGS.map(([bag, job, leftMs]) => ({ bag, job, leftMs, out: bestItems(bag, job, leftMs) })),
  cases: CASES.map((c) => {
    const base: BaseState = { ...createBaseState(c.state.lastUpdated), ...c.state };
    const world: World = { liberations: c.liberations ?? [] };
    return {
      name: c.name,
      resources: c.state.resources,
      levels: c.state.levels,
      lastUpdated: c.state.lastUpdated,
      now: c.now,
      liberations: world.liberations,
      baseRatePerHour: productionPerHour(c.state.levels, 1),
      cap: storageCap(c.state.levels.hq),
      liberatedCountAtLastUpdated: liberatedCount(world, c.state.lastUpdated),
      multiplierAtLastUpdated: productionMultiplier(world, c.state.lastUpdated),
      expected: accrue(base, c.now, world).resources,
    };
  }),
});

interface UpgradeCase {
  readonly name: string;
  readonly building: BuildingId;
  readonly levels: Record<BuildingId, number>;
  readonly resources: Resources;
  readonly queue: BaseState["queue"];
  readonly queue2?: BaseState["queue"];
}

const resourcesOf = (v: number): Resources => ({ food: v, materiel: v, funds: v, support: v, water: v, fuel: v });

/** Upgrade checks over every building, level, HQ level and wallet that matters: the GDScript display check must match `checkUpgrade`. */
const upgradeCases = (): UpgradeCase[] => {
  const out: UpgradeCase[] = [];
  const at = (building: BuildingId, level: number, hq: number): Record<BuildingId, number> => ({ ...DEVELOPED_LEVELS, hq, [building]: level });
  for (const building of BUILDING_IDS)
    for (const level of [1, 2, 9, MAX_BUILDING_LEVEL])
      for (const hq of [1, MAX_BUILDING_LEVEL])
        for (const [wallet, resources] of [["none", resourcesOf(0)], ["rich", resourcesOf(1_000_000)]] as const)
          out.push({ name: `${building} L${level} hq${hq} ${wallet}`, building, levels: at(building, level, hq), resources, queue: null });
  // The wallet exactly at the price, and one short on the first priced resource.
  for (const building of BUILDING_IDS)
    for (const level of [1, 2, 9]) {
      const levels = at(building, level, MAX_BUILDING_LEVEL);
      const quote = nextLevelQuote(building, levels[building]);
      if (quote === null) continue;
      out.push({ name: `${building} L${level} exact`, building, levels, resources: { ...quote.cost }, queue: null });
      const short = { ...quote.cost };
      const first = RESOURCE_IDS.find((r) => short[r] > 0);
      if (first !== undefined) short[first] -= 1;
      out.push({ name: `${building} L${level} short by one`, building, levels, resources: short, queue: null });
    }
  // Both teams at work elsewhere.
  for (const building of BUILDING_IDS)
    out.push({
      name: `${building} while the queue is busy`,
      building,
      levels: at(building, 1, MAX_BUILDING_LEVEL),
      resources: resourcesOf(1_000_000),
      queue: { building: building === "farm" ? "armory" : "farm", toLevel: 2, startedAt: 1000, endsAt: 31_000 },
      queue2: { building: building === "hq" ? "treasury" : "hq", toLevel: 2, startedAt: 2000, endsAt: 62_000 },
    });
  // One of the two teams is free, unless it is this very building the other one works on, or the second team has not come yet.
  for (const building of BUILDING_IDS)
    for (const [at_, hq] of [["farm", MAX_BUILDING_LEVEL], ["farm", SECOND_BUILDER_HQ - 1], ["farm", SECOND_BUILDER_HQ]] as const)
      out.push({
        name: `${building} beside the ${at_}, hq${hq}`,
        building,
        levels: at(building, 1, hq),
        resources: resourcesOf(1_000_000),
        queue: { building: at_, toLevel: 2, startedAt: 1000, endsAt: 31_000 },
      });
  return out;
};

/** Golden cases for `UpgradeView.check` (GDScript): inputs are an already-advanced base, expected is the real `checkUpgrade`. */
export const buildGodotUpgradeFixtures = (): unknown => ({
  cases: upgradeCases().map((c) => {
    const state: BaseState = { ...createBaseState(0), levels: c.levels, resources: c.resources, queue: c.queue, queue2: c.queue2 ?? null };
    return { name: c.name, building: c.building, levels: c.levels, resources: c.resources, queue: c.queue, queue2: c.queue2 ?? null, expected: checkUpgrade(state, c.building) };
  }),
});

/**
 * Golden cases for `HealModel` (GDScript): an already-advanced base (infirmary level, wounded, resources, a batch in or not), and
 * what the real `planHealing`, `healingQuote` and `checkHealing` say about it.
 */
export const buildGodotHealFixtures = (): unknown => {
  const t = (infantry: number) => ({ ...ZERO_TROOPS, infantry });
  const r = (food: number, materiel: number, funds: number) => ({ food, materiel, funds, support: 0, water: 0, fuel: 0 });
  const inputs = [
    { name: "nobody wounded", infirmary: 1, wounded: t(0), resources: r(500, 500, 500), busy: false },
    { name: "a few, plenty of resources", infirmary: 1, wounded: t(8), resources: r(5000, 5000, 5000), busy: false },
    { name: "more than one batch", infirmary: 1, wounded: t(52), resources: r(5000, 5000, 5000), busy: false },
    { name: "a bigger infirmary", infirmary: 4, wounded: t(52), resources: r(5000, 5000, 5000), busy: false },
    { name: "resources pay for some", infirmary: 3, wounded: t(40), resources: r(97.6, 41.2, 13.9), busy: false },
    { name: "nothing can be paid", infirmary: 2, wounded: t(5), resources: r(3, 1, 0), busy: false },
    { name: "a batch is already in", infirmary: 2, wounded: t(5), resources: r(5000, 5000, 5000), busy: true },
  ];
  return {
    cases: inputs.map((c) => {
      const state: BaseState = {
        ...createBaseState(0),
        levels: { ...createBaseState(0).levels, infirmary: c.infirmary },
        wounded: c.wounded,
        resources: c.resources,
        healing: c.busy ? { troops: t(1), startedAt: 0, endsAt: 1 } : null,
      };
      const plan = planHealing(state);
      return { ...c, expected: { plan, quote: healingQuote(plan), reason: checkHealing(state) } };
    }),
  };
};

const TERRAIN_LETTER: Readonly<Record<TerrainId, string>> = { plain: "p", hills: "h", forest: "f", mountain: "m" };

/** Seeds include the edges of the unsigned 32-bit range: `seed + 1` and `seed + 7919` wrap there. */
const MAP_SEEDS = [0, 1, 7, 12345, 987654321, 4294967294, 4294967295] as const;

const HASH_INPUTS: readonly (readonly number[])[] = [
  [0],
  [1, 2, 3],
  [12345, 4, 5],
  [4294967295, 63, 63],
  [4294967296, -1, -1],
  [7, -3, 9],
  [987654321 + 7919, 3, 3, 2],
  [4294967295 + 7919, 0, 0, 1],
  [5, 2147483648, 4294967295],
];

const NOISE_SAMPLES: readonly (readonly [number, number, number, number])[] = [
  [0, 0, 0, 8],
  [1, 5, 9, 3],
  [12345, 31, 17, 8],
  [12345, 63, 63, 3],
  [4294967295, 10, 20, 8],
  [4294967295 + 1, 10, 20, 3],
  [7, -5, -2, 8],
];

/**
 * Golden data for the client's port of the seed-derived map math (hash, value noise, terrain, regions).
 * Grids are one character per tile, row-major by y: terrain p/h/f/m, regions as a hex digit, base sites 1/0.
 */
export const buildGodotMapFixtures = (): unknown => {
  // Golden data stays at 64 tiles: the functions take the size, and the full map would make the fixtures nine times bigger.
  const size = 64;
  const cells = Math.ceil(size / REGION_CELL);
  if (cells * cells > 16) throw new Error("region ids no longer fit one hex digit: change the map fixture encoding");
  return {
    size,
    hash: HASH_INPUTS.map((inputs) => ({ inputs, out: hash32(...inputs) })),
    noise: NOISE_SAMPLES.map(([seed, x, y, cell]) => ({ seed, x, y, cell, out: valueNoise(seed, x, y, cell) })),
    seeds: MAP_SEEDS.map((seed) => {
      const terrain: string[] = [];
      const regions: string[] = [];
      const baseSites: string[] = [];
      const wet: string[] = [];
      for (let y = 0; y < size; y++) {
        let t = "";
        let r = "";
        let b = "";
        let w = "";
        for (let x = 0; x < size; x++) {
          t += TERRAIN_LETTER[terrainAt(seed, x, y)];
          r += regionAt(seed, x, y, size).toString(16);
          b += baseSiteOk(seed, x, y, size) ? "1" : "0";
          w += dryGround(seed, x, y, 1, 0, size) ? "0" : "1";
        }
        terrain.push(t);
        regions.push(r);
        baseSites.push(b);
        wet.push(w);
      }
      const sites = Array.from({ length: cells * cells }, (_, id) => regionSite(seed, id, size));
      const zones = zonesOf(seed, size).map((z) => ({ x: z.x, y: z.y, radius: z.radius }));
      return { seed, terrain, regions, baseSites, wet, sites, zones };
    }),
  };
};
