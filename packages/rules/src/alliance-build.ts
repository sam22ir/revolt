import { isAllianceBuildingId, isLantern, LANTERN_IDS, type AllianceBuildingId } from "./alliance-building-id.ts";
import type { AllianceRank } from "./alliance.ts";
import { ALLIANCE_BUILDINGS, ALLIANCE_LEVELS, ALLIANCE_MAX_LEVEL } from "./data/alliance-buildings.ts";
import { RALLY_MAX_PARTICIPANTS } from "./data/alliance.ts";
import { allianceStat } from "./alliance-lessons.ts";
import type { LessonPoints } from "./alliance-perks.ts";
import { buildNeeds, radiusAt, siteLevel, topLevel } from "./alliance-site.ts";
import type { EraId } from "./era-id.ts";
import { RESOURCE_IDS, type ResourceId } from "./resource-id.ts";
import { ZERO_RESOURCES, type Resources } from "./resources.ts";
import { allianceTerritory, checkBuildingSpot, growTerritory, TERRITORY_BLOCK_REASONS, tileKey, type TerritoryBlockReason, type TerritoryCheck, type TileKey } from "./alliance-territory.ts";
import type { CapturedZone } from "./alliance-zones.ts";
import type { MapPoint } from "./base-state.ts";
import { buildingFootprint, hqFootprint } from "./alliance-footprint.ts";
import { STRONGHOLD_SPAN } from "./data/map.ts";
import { footprintGap, footprintTiles, squaresOf, type Footprint } from "./footprint.ts";
import { crewMax, workBy, workEndsAt } from "./alliance-work.ts";

/** One alliance building on the map. Each kind is built once, so the kind is its key. */
export interface AllianceBuildSite extends MapPoint {
  readonly building: AllianceBuildingId;
  /** The level it works at: 0 while it is first built. While it is being raised it keeps working at the level it has. */
  readonly level?: number;
  /** Resources donated to the build under way (or the last one), per resource. Never above what it asks. */
  readonly donated: Resources;
  /** The soldiers at the site now (the ones who built it, once it stands). */
  readonly workers: number;
  /** The work done by `workAt`, in soldier-milliseconds (src/alliance-work.ts), and when that was counted. Absent before anyone came. */
  readonly workDone?: number;
  readonly workAt?: number | null;
  readonly startedAt: number;
  /** Epoch ms when the soldiers at the site will be done; null (or absent) while nobody is there. */
  readonly finishAt?: number | null;
  /** Epoch ms when the build finished, or null while in progress. */
  readonly completedAt: number | null;
}

export interface AllianceBuildings {
  readonly hq: MapPoint;
  /** Total donation points earned by the alliance. The level follows from this. */
  readonly donationPoints: number;
  readonly builds: readonly AllianceBuildSite[];
  /** Captured colonial zones. Optional: absent means none. They join the territory like finished buildings do. */
  readonly zones?: readonly CapturedZone[];
  /** Points given to its lessons. Optional: absent means none. */
  readonly lessons?: LessonPoints;
}

export const ALLIANCE_BUILD_BLOCK_REASONS = [
  "no_permission",
  "unknown_building",
  "wrong_era",
  "already_built",
  "slots_full",
  "lanterns_full",
  "no_build",
  "build_done",
  "top_level",
  "alliance_level",
  "nothing_offered",
  "not_ready",
  "bad_amount",
  "not_enough_troops",
  "no_hq",
  "crew_full",
  "not_enough_fuel",
  ...TERRITORY_BLOCK_REASONS,
] as const;
export type AllianceBuildBlockReason = (typeof ALLIANCE_BUILD_BLOCK_REASONS)[number];

export type AllianceBuildResult<T> = ({ readonly ok: true } & T) | { readonly ok: false; readonly reason: AllianceBuildBlockReason };

const isCount = (v: number): boolean => Number.isFinite(v) && Number.isInteger(v) && v > 0;
/** A non-negative whole amount; anything else counts as zero. */
const wholeOrZero = (v: number): number => (Number.isFinite(v) && v > 0 ? Math.floor(v) : 0);

/** The alliance level for a donation total: the highest level whose points are reached. Level 1 for zero or less. */
export const allianceLevelFor = (points: number): number => {
  const p = wholeOrZero(points);
  let level = 1;
  ALLIANCE_LEVELS.forEach((row, i) => {
    if (p >= row.donationPoints) level = i + 1;
  });
  return level;
};

/** The building slot cap for a level. Out-of-range levels clamp to the nearest row. */
export const slotsFor = (level: number): number => ALLIANCE_LEVELS[clampLevel(level) - 1]?.slots ?? 1;

const clampLevel = (level: number): number => Math.min(ALLIANCE_MAX_LEVEL, Math.max(1, Math.floor(Number.isFinite(level) ? level : 1)));

/** The HQ's territory radius at a level. */
export const hqRadiusFor = (level: number): number => ALLIANCE_LEVELS[clampLevel(level) - 1]?.hqRadius ?? 0;

/** How many members an alliance may have: by its level, and what "open tents" adds. */
export const memberCap = (level: number, lessons: LessonPoints): number => (ALLIANCE_LEVELS[clampLevel(level) - 1]?.members ?? 0) + allianceStat("members", lessons);

/** How many lantern posts it may have standing or being built. */
export const lanternCap = (level: number, lessons: LessonPoints): number => Math.min(LANTERN_IDS.length, (ALLIANCE_LEVELS[clampLevel(level) - 1]?.lanterns ?? 0) + allianceStat("lanterns", lessons));

/** How many may march in one of its rallies. */
export const rallyCap = (lessons: LessonPoints): number => RALLY_MAX_PARTICIPANTS + allianceStat("rally_size", lessons);

/** What the build under way at a site asks: the level after the one it has. `lessons` are the alliance's: its masons may be quicker. */
export const siteNeeds = (site: AllianceBuildSite, lessons: LessonPoints = {}): ReturnType<typeof buildNeeds> =>
  buildNeeds(site.building, siteLevel(site) + (site.completedAt === null ? 1 : 0), allianceStat("build_time", lessons));

/** A standing building's disc, with the building's radius. */
const finishedCentres = (state: AllianceBuildings): (MapPoint & { readonly radius: number; readonly building: AllianceBuildingId })[] =>
  state.builds
    .filter((b) => siteLevel(b) > 0)
    .map((b) => ({ x: b.x, y: b.y, radius: radiusAt(b.building, siteLevel(b)), building: b.building }));

/** The alliance's territory: its HQ, finished linked buildings and captured zones, grown from the HQ through each other. */
export interface AllianceTerritoryOf {
  readonly tiles: ReadonlySet<TileKey>;
  /** Finished buildings still linked to the HQ. */
  readonly active: readonly { readonly building: AllianceBuildingId }[];
  /** Finished buildings cut off from the HQ. They return when reconnected. */
  readonly inactive: readonly { readonly building: AllianceBuildingId }[];
  /** Regions of the captured zones linked to the HQ. */
  readonly zonesHeld: readonly number[];
  /** Regions of the captured zones cut off from the HQ. */
  readonly zonesCut: readonly number[];
}

/** The alliance's territory from its HQ, finished buildings and captured zones. `blocked` holds tiles other alliances claim. */
export const allianceTerritoryOf = (state: AllianceBuildings, blocked: ReadonlySet<TileKey> = new Set()): AllianceTerritoryOf => {
  const hq = { x: state.hq.x, y: state.hq.y, radius: hqRadiusFor(allianceLevelFor(state.donationPoints)) };
  const buildings = finishedCentres(state);
  const zones = state.zones ?? [];
  const g = growTerritory<(typeof buildings)[number] | CapturedZone>(hq, [...buildings, ...zones], blocked);
  // growTerritory hands back the candidates themselves, so identity tells a building from a zone.
  const reached = new Set<unknown>(g.reached);
  return {
    tiles: g.tiles,
    active: buildings.filter((c) => reached.has(c)).map((c) => ({ building: c.building })),
    inactive: buildings.filter((c) => !reached.has(c)).map((c) => ({ building: c.building })),
    zonesHeld: zones.filter((z) => reached.has(z)).map((z) => z.id),
    zonesCut: zones.filter((z) => !reached.has(z)).map((z) => z.id),
  };
};

/**
 * Can an alliance attack a colonial zone whose stronghold is at (x, y)? The stronghold's tile must be on the map, not held by
 * another alliance, and inside or touching the alliance's territory. Zones captured earlier count as territory.
 */
export const checkZoneAttack = (state: AllianceBuildings, x: number, y: number, blocked: ReadonlySet<TileKey> = new Set()): TerritoryCheck => {
  const territory = allianceTerritoryOf(state, blocked).tiles;
  const middle = checkBuildingSpot(x, y, territory, blocked);
  if (middle.ok || middle.reason !== "not_connected") return middle;
  // The fortress is as wide as its squares: reaching any of them is reaching it.
  return footprintTiles(squaresOf({ x, y }, STRONGHOLD_SPAN)).some((t) => checkBuildingSpot(t.x, t.y, territory, blocked).ok) ? { ok: true } : middle;
};

/** Free tiles between a building's ground and the next one's, or the headquarters'. */
export const BUILD_SPACING = 1;
/** Two lantern posts stand at least this far apart, so a chain is worth its length. */
export const LANTERN_SPACING = 4;
const apart = (a: MapPoint, b: MapPoint): number => Math.max(Math.abs(a.x - b.x), Math.abs(a.y - b.y));

/** Tiles left free between a building's ground and any camp, post, site, village or headquarters, so none hides another. */
export const BUILD_CLEARANCE = 1;

/** Whether a building may take this ground: every tile of it on the map, nobody else's, and inside or touching the alliance's own. */
export const checkGround = (f: Footprint, territory: ReadonlySet<TileKey>, blocked: ReadonlySet<TileKey> = new Set()): TerritoryCheck => {
  for (const t of footprintTiles(f)) {
    const r = checkBuildingSpot(t.x, t.y, territory, blocked);
    if (!r.ok) return r;
  }
  return { ok: true };
};

/** The kind a leader asks for to get the next lantern post: which of LANTERN_IDS it becomes is not theirs to say. */
export const LANTERN_KIND = "lantern";

/**
 * Start a build. Leaders only. The kind must belong to this era, be unbuilt, fit the level's slot cap, and sit on a spot
 * that is connected to the territory and not held by another alliance or already used by another build. Lantern posts ("lantern") have a
 * limit of their own and take no slot.
 */
export const startBuild = (
  state: AllianceBuildings,
  input: { readonly actor: AllianceRank; readonly era: EraId; readonly building: string; readonly x: number; readonly y: number; readonly now: number },
  blocked: ReadonlySet<TileKey> = new Set(),
): AllianceBuildResult<{ readonly state: AllianceBuildings; readonly site: AllianceBuildSite }> => {
  if (input.actor !== "leader") return { ok: false, reason: "no_permission" };
  const level = allianceLevelFor(state.donationPoints);
  const posts = state.builds.filter((b) => isLantern(b.building));
  const lantern = input.building === LANTERN_KIND;
  if (lantern && posts.length >= lanternCap(level, state.lessons ?? {})) return { ok: false, reason: "lanterns_full" };
  const building = lantern ? LANTERN_IDS.find((id) => !posts.some((b) => b.building === id)) : input.building;
  if (!isAllianceBuildingId(building) || (!lantern && isLantern(building))) return { ok: false, reason: "unknown_building" };
  const def = ALLIANCE_BUILDINGS[building];
  if (def.era !== input.era) return { ok: false, reason: "wrong_era" };
  if (state.builds.some((b) => b.building === building)) return { ok: false, reason: "already_built" };
  if (!lantern && state.builds.length - posts.length >= slotsFor(level)) return { ok: false, reason: "slots_full" };
  const ground = buildingFootprint(building, input);
  if ([hqFootprint(state.hq), ...state.builds.map((b) => buildingFootprint(b.building, b))].some((f) => footprintGap(f, ground) < BUILD_SPACING)) return { ok: false, reason: "tile_taken" };
  if (lantern && posts.some((b) => apart(b, input) < LANTERN_SPACING)) return { ok: false, reason: "tile_taken" };
  const spot = checkGround(ground, allianceTerritoryOf(state, blocked).tiles, blocked);
  if (!spot.ok) return spot;
  const site: AllianceBuildSite = {
    building,
    level: 0,
    x: input.x,
    y: input.y,
    donated: ZERO_RESOURCES,
    workers: 0,
    startedAt: input.now,
    completedAt: null,
  };
  return { ok: true, state: { ...state, builds: [...state.builds, site] }, site };
};

/**
 * Begin raising a standing building by one level. Leaders only, one level at a time, and never above the alliance's own level. The
 * building keeps working meanwhile; the donation and the workers are asked for again.
 */
export const raiseBuild = (state: AllianceBuildings, input: { readonly actor: AllianceRank; readonly building: string; readonly now: number }): AllianceBuildResult<{ readonly state: AllianceBuildings; readonly site: AllianceBuildSite }> => {
  if (input.actor !== "leader") return { ok: false, reason: "no_permission" };
  const site = state.builds.find((b) => b.building === input.building);
  if (site === undefined || site.completedAt === null) return { ok: false, reason: site === undefined ? "no_build" : "already_built" };
  const level = siteLevel(site);
  if (level >= topLevel(site.building)) return { ok: false, reason: "top_level" };
  if (level >= allianceLevelFor(state.donationPoints)) return { ok: false, reason: "alliance_level" };
  const next: AllianceBuildSite = { ...site, level, donated: ZERO_RESOURCES, workers: 0, workDone: 0, workAt: null, startedAt: input.now, finishAt: null, completedAt: null };
  return { ok: true, state: { ...state, builds: state.builds.map((b) => (b.building === site.building ? next : b)) }, site: next };
};

/** The donation still needed per resource for a build. */
export const donationLeft = (site: AllianceBuildSite): Resources => {
  const need = siteNeeds(site).donation;
  const out: Record<ResourceId, number> = { ...ZERO_RESOURCES };
  for (const id of RESOURCE_IDS) out[id] = Math.max(0, need[id] - site.donated[id]);
  return out;
};

/** True once every resource of the donation is in. */
export const donationMet = (site: AllianceBuildSite): boolean => RESOURCE_IDS.every((id) => donationLeft(site)[id] === 0);

/**
 * Donate to a build. Each resource is clamped to what the build still needs and to what the donor holds. Negative, zero or
 * non-finite amounts give nothing. Accepted amounts add to the build and to the alliance's donation points (1 per unit).
 */
export const donate = (
  state: AllianceBuildings,
  building: string,
  offer: Partial<Resources>,
  donor: Resources,
): AllianceBuildResult<{ readonly state: AllianceBuildings; readonly donor: Resources; readonly accepted: Resources }> => {
  const site = state.builds.find((b) => b.building === building);
  if (site === undefined) return { ok: false, reason: "no_build" };
  if (site.completedAt !== null) return { ok: false, reason: "build_done" };
  const left = donationLeft(site);
  const accepted: Record<ResourceId, number> = { ...ZERO_RESOURCES };
  const after: Record<ResourceId, number> = { ...donor };
  for (const id of RESOURCE_IDS) {
    accepted[id] = Math.min(wholeOrZero(offer[id] ?? 0), left[id], wholeOrZero(donor[id]));
    after[id] = donor[id] - accepted[id];
  }
  const total = RESOURCE_IDS.reduce((sum, id) => sum + accepted[id], 0);
  if (total === 0) return { ok: false, reason: "nothing_offered" };
  const donated = { ...site.donated };
  for (const id of RESOURCE_IDS) donated[id] = site.donated[id] + accepted[id];
  const next: AllianceBuildSite = { ...site, donated };
  return {
    ok: true,
    state: {
      ...state,
      donationPoints: state.donationPoints + total,
      builds: state.builds.map((b) => (b.building === building ? next : b)),
    },
    donor: after,
    accepted,
  };
};

/**
 * Soldiers reach a build at `at` and go to work with those already there: what was done so far is counted, and the end comes sooner
 * (src/alliance-work.ts). The first of them start it, once its supplies are in. Call finishBuild for `at` first: a build that was done by
 * then takes nobody.
 */
export const deliverWorkers = (state: AllianceBuildings, building: string, strength: number, at: number): AllianceBuildResult<{ readonly state: AllianceBuildings }> => {
  const site = state.builds.find((b) => b.building === building);
  if (site === undefined) return { ok: false, reason: "no_build" };
  if (site.completedAt !== null) return { ok: false, reason: "build_done" };
  if (!donationMet(site)) return { ok: false, reason: "not_ready" };
  if (!isCount(strength)) return { ok: false, reason: "bad_amount" };
  return { ok: true, state: withCrew(state, site, site.workers + strength, at) };
};

/** `count` soldiers leave a build that is not done yet: the work they did stays done. */
export const withdrawWorkers = (state: AllianceBuildings, building: string, count: number, at: number): AllianceBuildings => {
  const site = state.builds.find((b) => b.building === building);
  return site === undefined || site.completedAt !== null ? state : withCrew(state, site, Math.max(0, site.workers - wholeOrZero(count)), at);
};

/** The build with `workers` soldiers at it from `at` on. */
const withCrew = (state: AllianceBuildings, site: AllianceBuildSite, workers: number, at: number): AllianceBuildings => {
  const need = siteNeeds(site, state.lessons);
  const crew: AllianceBuildSite = { ...site, workers, workDone: workBy(site, need, at), workAt: Math.max(at, site.workAt ?? at) };
  const next = { ...crew, finishAt: workEndsAt(crew, need) };
  return { ...state, builds: state.builds.map((b) => (b.building === site.building ? next : b)) };
};

/** The build of `building` done, if its workers' time is up by `now`: it stands a level higher, since the moment they finished. Else the state as it was. */
export const finishBuild = (state: AllianceBuildings, building: string, now: number): AllianceBuildings => {
  const site = state.builds.find((b) => b.building === building);
  const at = site?.finishAt ?? null;
  if (site === undefined || site.completedAt !== null || at === null || at > now) return state;
  const next: AllianceBuildSite = { ...site, level: siteLevel(site) + 1, finishAt: null, completedAt: at };
  return { ...state, builds: state.builds.map((b) => (b.building === building ? next : b)) };
};

/** How many more soldiers find work on a build: the most it has room for, less those there and those on their way (never below 0). */
export const workersWanted = (site: AllianceBuildSite, onTheWay: number): number => Math.max(0, crewMax(siteNeeds(site)) - site.workers - wholeOrZero(onTheWay));

/**
 * Tiles other alliances hold: their territory, and the spot of each of their builds (a build claims its spot when it starts,
 * finished or not). Pass every alliance on the server except the one building.
 */
export const claimedTiles = (others: readonly AllianceBuildings[]): Set<TileKey> => {
  const out = new Set<TileKey>();
  for (const o of others) {
    for (const k of allianceTerritoryOf(o).tiles) out.add(k);
    for (const b of o.builds) for (const t of footprintTiles(buildingFootprint(b.building, b))) out.add(tileKey(t.x, t.y));
  }
  return out;
};
