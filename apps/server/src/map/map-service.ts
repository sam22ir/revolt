import {
  advance,
  BASE_SPAN,
  BUILD_CLEARANCE,
  buildingFootprint,
  footprintGap,
  footprintTiles,
  groundOk,
  hastenMarch,
  hqFootprint,
  TENTS,
  turnMarch,
  type Footprint,
  type MarchOrderBlockReason,
  lessonBonus,
  aidOutcome,
  aidPlan,
  heroStat,
  postureOf,
  regionAt,
  tacticModifier,
  kindModifier,
  tacticWaitMs,
  LIBERATION_HOLD_MS,
  LIBERATION_HOLD_PER_WIN_MS,
  type BackgroundId,
  backgroundOfServer,
  isBackgroundId,
  checkAid,
  DEFAULT_BACKGROUND,
  PROTECTION_RADIUS,
  placeVillages,
  recordHelp,
  startAid,
  trustLevelWith,
  villageDay,
  villageNeed,
  type AidBlockReason,
  type MapVillage,
  type MapVillageView,
  checkMarch,
  checkHarvest,
  fightNpc,
  geographyOf,
  harvestCarry,
  harvestedAt,
  harvestTiming,
  maxHarvestMs,
  zonesOf,
  combineModifiers,
  NO_BATTLE_MODIFIER,
  heroBattleModifier,
  veteranModifier,
  loadoutIds,
  HQ_MOVE_COOLDOWN_MS,
  isGatherOption,
  gearFound,
  baseSiteOk,
  isTroops,
  migrateTroops,
  MAP_SIZE,
  STRONGHOLD_LEVEL,
  isFirstWin,
  NPC_COUNT_BY_LEVEL,
  NPC_RESPAWN_MS,
  npcLevel,
  placeSites,
  PLACEMENT_SPACING,
  isOnMap,
  campFootprint,
  npcFootprint,
  npcSpan,
  placeSights,
  SCATTER_SPACING,
  sightFootprint,
  siteFootprint,
  squaresOf,
  STRONGHOLD_CLEARANCE,
  STRONGHOLD_SPACING,
  STRONGHOLD_SPAN,
  tentsFootprint,
  TENTS_SPAN,
  villageFootprint,
  type MapSight,
  addParcel,
  befriend,
  FORTRESS_PARCEL,
  giftsOf,
  NEIGHBOUR_ALLIES,
  thanksFor,
  planMarch,
  recallTiming,
  regionsOf,
  rallyTiming,
  RALLY_MAX_PARTICIPANTS,
  resolveRally,
  settleMarch,
  seasonAt,
  snapshotHeroes,
  SITE_RESOURCE,
  startMarch,
  strongholdTile,
  landAt,
  expeditionStands,
  expeditionTroops,
  targetGone,
  travelMs,
  ZERO_RESOURCES,
  ZERO_TROOPS,
  CHEST_FROM_LEVEL,
  mapTroops,
  type ChestKind,
  type CompanionView,
  ALLIANCE_RALLY_WIN_POINTS,
  type AllianceBlockReason,
  type BaseState,
  type BattleReport,
  type HeroId,
  type Geography,
  type HarvestBlockReason,
  type HeroLoadout,
  type LiberationView,
  type MapNpcView,
  type NeighboursView,
  type MapPoint,
  type MapSite,
  type MapSiteView,
  type MapGeographyWire,
  type MapSnapshot,
  type MarchBlockReason,
  type MarchHeroes,
  type MarchOutcome,
  type MarchState,
  type RallyView,
  type Tactic,
  type Troops,
  type World,
} from "@revolt/rules";
import { loadBase, saveBase, saveBaseStatement } from "../db/bases.ts";
import type { Db } from "../db/db.ts";
import { awardStatements } from "../db/live.ts";
import { closeLiberation, loadWorld, openLiberation } from "../db/liberations.ts";
import { dropZoneStatement, openZone } from "../db/alliance-zones.ts";
import { rallyWinStatements } from "../db/alliance-buildings.ts";
import { chestStatement } from "../db/alliance-together.ts";
import { lanternWinStatement } from "../db/alliance-lanterns.ts";
import { insertReport } from "../db/reports.ts";
import type { MapSql } from "./map-sql.ts";
import { Neighbours } from "./neighbours.ts";

/** How far from a tapped tile, in tiles, a camp or tents look for free ground. */
const SETTLE_REACH = 7;

export type MapEvent =
  | { readonly type: "map_changed" }
  /** Only the neighbours did something: the targets that are gone, and the ids of the new ones. */
  | { readonly type: "neighbours_changed"; readonly gone: readonly string[]; readonly added: readonly string[] }
  | { readonly type: "report"; readonly accountId: string; readonly report: BattleReport }
  | { readonly type: "base_changed"; readonly accountId: string };

/** A map operation's answer plus what changed, for the host to push to clients. */
export interface MapOp<T> {
  readonly value: T;
  readonly events: readonly MapEvent[];
}

/** Who is calling, as the Worker knows them from D1. The map keeps a copy so its snapshots can show names and alliances. */
export interface MapViewer {
  readonly accountId: string;
  readonly handle: string;
  readonly allianceId: string | null;
  readonly allianceTag: string | null;
  /** How far their camp has come (campLook), when the caller has read it; left out, the map keeps what it knew. */
  readonly look?: number;
  /** The land they come from: their camp is first set down there, and keeps its look wherever it goes. Left out, the map keeps what it knew. */
  readonly home?: BackgroundId;
  /** For a rally they call: how much harder their alliance makes it hit, and how many computer-run camps keep the alliance company. */
  readonly force?: number;
  readonly companions?: number;
  /** The march leaves from the tents of their expedition, not from their camp. */
  readonly tents?: true;
}

/** Where a camp or tents were set down, and the land that is in. */
export interface PlacedAt extends MapPoint {
  readonly land: BackgroundId;
}

/** An alliance's headquarters, and the alliance level the map draws it at. */
export interface HqPlace extends MapPoint {
  readonly level: number;
  readonly rallyPlaces: number;
  /** Its buildings as the map knows them (buildingsKey), so the Worker can tell when it must be told. */
  readonly buildings: string;
}

/** A building of an alliance as the map draws it. */
export interface AllyBuilding extends MapPoint {
  readonly building: string;
  readonly level: number;
}

/** The same buildings at the same places and levels have the same key. */
export const buildingsKey = (list: readonly AllyBuilding[]): string => [...list].map((b) => `${b.building}:${b.x}:${b.y}:${b.level}`).sort().join("|");

export type SendMarchReason = MarchBlockReason | "target_gone" | AllianceBlockReason | HarvestBlockReason | AidBlockReason;

/** Why a harvest cannot be called home: not a harvest march, not yet at the site, or its leave is already scheduled. */
export type RecallHarvestReason = "not_harvest" | "not_at_site" | "already_leaving";

export type RecallHarvestResult =
  | { readonly ok: true; readonly state: BaseState }
  | { readonly ok: false; readonly reason: RecallHarvestReason; readonly state: BaseState }
  | { readonly ok: false; readonly error: "not_found" };

export type SendMarchResult =
  | { readonly ok: true; readonly state: BaseState }
  | { readonly ok: false; readonly reason: SendMarchReason; readonly state: BaseState }
  | { readonly ok: false; readonly error: "not_found" | "conflict" };

/** What an order to a march already out came to (rules: src/march-orders.ts). */
export type MarchOrderAnswer =
  | { readonly ok: true; readonly state: BaseState }
  | { readonly ok: false; readonly reason: MarchOrderBlockReason | RecallHarvestReason; readonly state: BaseState }
  | { readonly ok: false; readonly error: "not_found" | "conflict" };

export type HqResult = { readonly ok: true; readonly hq: MapPoint } | { readonly ok: false; readonly reason: AllianceBlockReason };

export interface MapServiceDeps {
  readonly sql: MapSql;
  readonly db: Db;
  /** Uniform in [0, 1): placement and battle seeds. */
  readonly random: () => number;
  readonly newId: () => string;
  /** Whether the game's own camps live on this map (src/map/neighbours.ts). */
  readonly neighbours?: boolean;
}

/** The way of an expedition's fighters, out (`home` false) or back. */
export interface TentsTrip {
  readonly id: string;
  readonly from: MapPoint;
  readonly to: MapPoint;
  readonly troops: Troops;
  readonly departAt: number;
  readonly arriveAt: number;
  readonly home: boolean;
}

/** A march row stuck in `pending` this long (its base write never finished) is checked against the base. */
export const PENDING_TIMEOUT_MS = 30_000;
const CAS_ATTEMPTS = 3;
/** The neighbours' doings are settled no more often than this. */
export const NEIGHBOUR_BEAT_MS = 12_000;
/** How far a camp that moves goes, in tiles: far enough to be gone, near enough to know the paths. */
const MOVE_LEAST = 5;
const MOVE_REACH = 12;
/** Raise it when the upkeep of a map (`upkeep`) or the ground rules it checks (`baseSiteOk`, the terrain) change, so every map has it done once more. */
const UPKEEP = 3;
/** `respawn_at` of a cleared stronghold: never reached by the clock. */
const STRONGHOLD_DOWN = Number.MAX_SAFE_INTEGER;

const SCHEMA = [
  "CREATE TABLE IF NOT EXISTS meta (key TEXT PRIMARY KEY, value)",
  `CREATE TABLE IF NOT EXISTS map_bases (account_id TEXT PRIMARY KEY, tag TEXT NOT NULL,
     x INTEGER NOT NULL, y INTEGER NOT NULL, created_at INTEGER NOT NULL)`,
  // The Worker's last word on who a player is. Written only when it changes.
  `CREATE TABLE IF NOT EXISTS map_players (account_id TEXT PRIMARY KEY, handle TEXT NOT NULL, alliance_id TEXT, alliance_tag TEXT)`,
  // A dead NPC keeps its row until it respawns elsewhere under a new id.
  // `region_id` marks a region's fixed stronghold. A cleared stronghold keeps `respawn_at = STRONGHOLD_DOWN`
  // until its region is freed again, so the roaming-NPC respawn never touches it.
  `CREATE TABLE IF NOT EXISTS npcs (id TEXT PRIMARY KEY, level INTEGER NOT NULL,
     x INTEGER NOT NULL, y INTEGER NOT NULL, respawn_at INTEGER, region_id INTEGER)`,
  // The source of truth for liberations; mirrored to D1 for the Worker (see db/liberations.ts).
  `CREATE TABLE IF NOT EXISTS liberations (region INTEGER NOT NULL, alliance_id TEXT, from_at INTEGER NOT NULL, until_at INTEGER,
     PRIMARY KEY (region, from_at))`,
  `CREATE TABLE IF NOT EXISTS alliance_hqs (alliance_id TEXT PRIMARY KEY, tag TEXT NOT NULL,
     x INTEGER NOT NULL, y INTEGER NOT NULL, moved_at INTEGER NOT NULL)`,
  // The tents of players' expeditions (rules: src/expedition.ts).
  `CREATE TABLE IF NOT EXISTS outposts (account_id TEXT PRIMARY KEY, x INTEGER NOT NULL, y INTEGER NOT NULL, created_at INTEGER NOT NULL)`,
  // Every alliance's buildings, as the Worker last told (D1 has the truth): what stands on the map stands there for everyone.
  `CREATE TABLE IF NOT EXISTS ally_buildings (alliance_id TEXT NOT NULL, building TEXT NOT NULL, x INTEGER NOT NULL, y INTEGER NOT NULL, level INTEGER NOT NULL,
     PRIMARY KEY (alliance_id, building))`,
  // status: open → done (fought). A rally's participants are its rows in `marches`.
  `CREATE TABLE IF NOT EXISTS rallies (id TEXT PRIMARY KEY, alliance_id TEXT NOT NULL, leader_handle TEXT NOT NULL,
     npc_id TEXT NOT NULL, npc_level INTEGER NOT NULL, from_x INTEGER NOT NULL, from_y INTEGER NOT NULL,
     to_x INTEGER NOT NULL, to_y INTEGER NOT NULL, gather_until INTEGER NOT NULL, arrive_at INTEGER NOT NULL,
     return_at INTEGER NOT NULL, seed INTEGER NOT NULL, status TEXT NOT NULL)`,
  // phase: pending (base not yet written) → outbound → returning; deleted on return.
  `CREATE TABLE IF NOT EXISTS marches (id TEXT PRIMARY KEY, account_id TEXT NOT NULL,
     npc_id TEXT NOT NULL, npc_level INTEGER NOT NULL,
     from_x INTEGER NOT NULL, from_y INTEGER NOT NULL, to_x INTEGER NOT NULL, to_y INTEGER NOT NULL,
     troops TEXT NOT NULL, seed INTEGER NOT NULL,
     depart_at INTEGER NOT NULL, arrive_at INTEGER NOT NULL, return_at INTEGER NOT NULL, phase TEXT NOT NULL,
     rally_id TEXT)`,
  "CREATE INDEX IF NOT EXISTS marches_account ON marches(account_id)",
];

interface MarchRow {
  readonly id: string;
  readonly account_id: string;
  readonly npc_id: string;
  readonly npc_level: number;
  readonly from_x: number;
  readonly from_y: number;
  readonly to_x: number;
  readonly to_y: number;
  readonly troops: string;
  readonly seed: number;
  readonly depart_at: number;
  readonly arrive_at: number;
  readonly return_at: number;
  /** `at_site`: a harvest march that has arrived and is gathering. Battle marches never use it. */
  readonly phase: "pending" | "outbound" | "at_site" | "returning";
  readonly rally_id: string | null;
  /** JSON of the MarchHeroes snapshot the base holds for this march; null without heroes. */
  readonly heroes: string | null;
  /** How the march fights; null on rallies, harvests and aid, and on marches from before the choice existed. */
  readonly tactic: Tactic | null;
  /** The resource site a harvest march holds; null for battle marches. */
  readonly site_id: string | null;
  /** When a harvest march leaves its site (window end, or the recall). Null for battle marches. */
  readonly leave_site_at: number | null;
  /** Help for a village: its {village, need, day, cost}, as JSON. Null for every other march. */
  readonly aid: string | null;
}

interface RallyRow {
  readonly id: string;
  readonly alliance_id: string;
  readonly leader_handle: string;
  readonly npc_id: string;
  readonly npc_level: number;
  readonly from_x: number;
  readonly from_y: number;
  readonly to_x: number;
  readonly to_y: number;
  readonly gather_until: number;
  readonly arrive_at: number;
  readonly return_at: number;
  readonly seed: number;
  readonly status: "open" | "done";
  /** Friendly neighbours marching along, as JSON [{id, infantry}]; null when none do. */
  readonly friends: string | null;
  readonly force: number | null;
}

interface NpcRow {
  readonly id: string;
  readonly level: number;
  readonly x: number;
  readonly y: number;
  readonly region_id: number | null;
  /** Raiders at a neighbour's gate: which camp's, and until when. */
  readonly camp_id?: string | null;
  readonly until?: number | null;
}

const MAP_CHANGED: MapEvent = { type: "map_changed" };

/** The heroes a march took, as the base snapshotted them at departure (this server wrote it); undefined without heroes. */
const parseMarchHeroes = (raw: string | null): MarchHeroes | undefined => (raw === null ? undefined : (JSON.parse(raw) as MarchHeroes));

const friendsOf = (r: RallyRow): { id: string; infantry: number }[] => (r.friends === null ? [] : (JSON.parse(r.friends) as { id: string; infantry: number }[]));

/** Stored troop counts; rows from before the infantry-only change are folded into infantry. */
const parseTroops = (raw: string): Troops => {
  const parsed: unknown = migrateTroops(JSON.parse(raw));
  return isTroops(parsed) ? parsed : ZERO_TROOPS;
};


/** A list as JSON where each viewer's own entries say `"mine":true`: written once, with only the owned entries swapped in. */
const ownable = <T extends { readonly mine: boolean }>(views: readonly T[], owners: readonly string[]): ((viewerId: string) => string) => {
  const mine = new Map<string, { at: number; length: number; json: string }[]>();
  let all = "[";
  views.forEach((v, i) => {
    const json = JSON.stringify(v);
    const owner = owners[i] ?? "";
    if (i > 0) all += ",";
    if (owner !== "") mine.set(owner, [...(mine.get(owner) ?? []), { at: all.length, length: json.length, json: JSON.stringify({ ...v, mine: true }) }]);
    all += json;
  });
  all += "]";
  return (viewerId) => {
    let out = "";
    let from = 0;
    for (const o of mine.get(viewerId) ?? []) {
      out += all.slice(from, o.at) + o.json;
      from = o.at + o.length;
    }
    return out + all.slice(from);
  };
};

/**
 * The world map of one server: base positions, NPC targets, alliance HQs, marches and rallies in flight.
 * Runs inside the map's Durable Object (one writer), which serialises calls (see MapHost).
 * Every number comes from `packages/rules`; times are the caller's `now`.
 */
export class MapService {
  /** Resource sites of this map, placed once from the seed. Never stored: `sites()` recomputes them the same way. */
  private sitesCache: readonly MapSite[] | null = null;
  private geographyCache: Geography | null = null;
  private villagesCache: readonly MapVillage[] | null = null;
  private sightsCache: readonly MapSight[] | null = null;
  /** Where the fortresses stand. They only move in `upkeep`. */
  private fortsCache: readonly Footprint[] | null = null;
  private readonly neighbours: Neighbours | null;

  /** The land (rules: src/lands.ts) a tile lies in. */
  private landOf(p: MapPoint): BackgroundId {
    return landAt(Number(this.meta("terrain_seed")), p.x, p.y);
  }

  private placed(p: MapPoint): PlacedAt {
    return { x: p.x, y: p.y, land: this.landOf(p) };
  }

  constructor(private readonly deps: MapServiceDeps) {
    for (const s of SCHEMA) deps.sql.exec(s);
    // A map created before rallies has no `rally_id` column; add it once.
    const columns = this.rows<{ name: string }>("SELECT name FROM pragma_table_info('marches')").map((c) => c.name);
    if (!columns.includes("rally_id")) deps.sql.exec("ALTER TABLE marches ADD COLUMN rally_id TEXT");
    // A map created before hero marches has no `heroes` column; add it once.
    if (!columns.includes("heroes")) deps.sql.exec("ALTER TABLE marches ADD COLUMN heroes TEXT");
    // A map created before harvests has no `site_id` or `leave_site_at`. A site holds one march row, so deleting the row frees it.
    if (!columns.includes("site_id")) deps.sql.exec("ALTER TABLE marches ADD COLUMN site_id TEXT");
    if (!columns.includes("leave_site_at")) deps.sql.exec("ALTER TABLE marches ADD COLUMN leave_site_at INTEGER");
    // A map created before villages has no `aid` column (the aid march's {village, need, day, cost}, as JSON).
    if (!columns.includes("aid")) deps.sql.exec("ALTER TABLE marches ADD COLUMN aid TEXT");
    // A map created before battle choices has no `tactic` column.
    if (!columns.includes("tactic")) deps.sql.exec("ALTER TABLE marches ADD COLUMN tactic TEXT");
    // A map created before the army struck back has no `held_until`: what is free then is held from now on (see `settle`).
    if (!this.rows<{ name: string }>("SELECT name FROM pragma_table_info('liberations')").some((c) => c.name === "held_until")) deps.sql.exec("ALTER TABLE liberations ADD COLUMN held_until INTEGER");
    // Indexes on migrated columns come after their ALTERs: an older table has neither column yet.
    deps.sql.exec("CREATE INDEX IF NOT EXISTS marches_rally ON marches(rally_id)");
    deps.sql.exec("CREATE UNIQUE INDEX IF NOT EXISTS marches_site ON marches(site_id) WHERE site_id IS NOT NULL");
    // A map created before strongholds has no `region_id` column, and holds roaming level-4 NPCs: drop them
    // (a rally already marching on one comes home unharmed, the same as for any vanished target).
    if (!this.rows<{ name: string }>("SELECT name FROM pragma_table_info('npcs')").some((c) => c.name === "region_id")) {
      deps.sql.exec("ALTER TABLE npcs ADD COLUMN region_id INTEGER");
    }
    if (!this.rows<{ name: string }>("SELECT name FROM pragma_table_info('map_players')").some((c) => c.name === "look")) {
      deps.sql.exec("ALTER TABLE map_players ADD COLUMN look INTEGER");
    }
    if (!this.rows<{ name: string }>("SELECT name FROM pragma_table_info('map_players')").some((c) => c.name === "home")) deps.sql.exec("ALTER TABLE map_players ADD COLUMN home TEXT");
    // A map created before the neighbours: raiders at a camp's gate, regions a computer-run alliance holds, friends in a rally.
    const has = (table: string, column: string): boolean => this.rows<{ name: string }>(`SELECT name FROM pragma_table_info('${table}')`).some((c) => c.name === column);
    if (!has("npcs", "camp_id")) deps.sql.exec("ALTER TABLE npcs ADD COLUMN camp_id TEXT");
    if (!has("npcs", "until")) deps.sql.exec("ALTER TABLE npcs ADD COLUMN until INTEGER");
    if (!has("liberations", "ally")) deps.sql.exec("ALTER TABLE liberations ADD COLUMN ally INTEGER");
    if (!has("rallies", "friends")) deps.sql.exec("ALTER TABLE rallies ADD COLUMN friends TEXT");
    // A map created before command posts worked: how much harder a rally hits.
    // A map created before the alliance village: how far the alliance has come, so its hall is drawn as large as it is.
    if (!has("alliance_hqs", "level")) deps.sql.exec("ALTER TABLE alliance_hqs ADD COLUMN level INTEGER NOT NULL DEFAULT 1");
    if (!has("alliance_hqs", "rally_places")) deps.sql.exec(`ALTER TABLE alliance_hqs ADD COLUMN rally_places INTEGER NOT NULL DEFAULT ${RALLY_MAX_PARTICIPANTS}`);
    if (!has("rallies", "force")) deps.sql.exec("ALTER TABLE rallies ADD COLUMN force REAL");
    this.neighbours =
      deps.neighbours === true
        ? new Neighbours({
            sql: deps.sql,
            random: deps.random,
            newId: deps.newId,
            place: (at, least, reach, span) => this.placeNear(at, least, reach, span),
            take: (region, npcId, ally, t) => this.liberate(region, this.rows<NpcRow>("SELECT * FROM npcs WHERE id = ?", npcId)[0]!, null, t, ally),
          })
        : null;
    // The few targets that are fortresses, raiders or down are found without reading all of them.
    deps.sql.exec("CREATE INDEX IF NOT EXISTS npcs_region ON npcs(region_id) WHERE region_id IS NOT NULL");
    deps.sql.exec("CREATE INDEX IF NOT EXISTS npcs_camp ON npcs(camp_id) WHERE camp_id IS NOT NULL");
    deps.sql.exec("CREATE INDEX IF NOT EXISTS npcs_down ON npcs(respawn_at) WHERE respawn_at IS NOT NULL");
    deps.sql.exec("CREATE INDEX IF NOT EXISTS npcs_x ON npcs(x)");
    this.upkeep();
  }

  /**
   * Brings a map made by older code or older numbers up to date: once, not at every start. The Durable Object sleeps between two beats of the
   * neighbours, so this runs every few seconds while somebody looks at the map, and Cloudflare counts each row it reads (free: 5 million a day).
   */
  private upkeep(): void {
    const wanted = JSON.stringify([UPKEEP, MAP_SIZE, STRONGHOLD_LEVEL, NPC_COUNT_BY_LEVEL]);
    if (this.meta("upkeep") === wanted) return;
    this.deps.sql.exec("DELETE FROM npcs WHERE level = ? AND region_id IS NULL AND camp_id IS NULL", STRONGHOLD_LEVEL);
    // Strongholds were level 4 before the ladder of fifteen levels.
    this.deps.sql.exec("UPDATE npcs SET level = ? WHERE region_id IS NOT NULL AND level <> ?", STRONGHOLD_LEVEL, STRONGHOLD_LEVEL);
    const thin = this.thinNpcs();
    // A map made at another size (or before sizes were stored, with a world in it) starts again: a new seed and an empty world.
    const madeAt = this.meta("map_size");
    const hasWorld = this.rows("SELECT 1 FROM map_bases UNION ALL SELECT 1 FROM npcs LIMIT 1").length > 0;
    if ((madeAt === null && hasWorld) || (madeAt !== null && Number(madeAt) !== MAP_SIZE)) this.startAfresh();
    this.setMeta("map_size", MAP_SIZE);
    if (this.meta("terrain_seed") === null) this.setMeta("terrain_seed", this.randomU32());
    this.moveStrongholds();
    this.ensureStrongholds();
    this.setSights();
    const clear = this.clearGround();
    this.fillNpcs();
    this.moveMisplaced();
    // Something a player marches on had to stay: look again at the next start.
    if (thin && clear) this.setMeta("upkeep", wanted);
  }

  /**
   * Moves any base, alliance HQ or computer-run camp that `baseSiteOk` refuses (placed before the rule, or before it changed), and any camp whose
   * squares lie on something else's, to a free tile. A player's camp on a sight stays: the sight makes room for it. Marches already out keep their timing and the start they were drawn from.
   */
  private moveMisplaced(): void {
    const seed = Number(this.meta("terrain_seed"));
    const tables: [string, string][] = [["map_bases", "account_id"], ["alliance_hqs", "alliance_id"], ...(this.neighbours === null ? [] : [["neighbours", "id"] as [string, string]])];
    for (const [table, key] of tables) {
      for (const r of this.rows<{ id: string; x: number; y: number }>(`SELECT ${key} AS id, x, y FROM ${table}`)) {
        const camp = campFootprint(r);
        if (baseSiteOk(seed, r.x, r.y) && (table === "alliance_hqs" || !this.standing({ [table === "map_bases" ? "account" : "neighbour"]: r.id, sights: table === "map_bases" }).some((f) => footprintGap(f, camp) < 0))) continue;
        let at: MapPoint;
        try {
          // Not far from where it was, else anywhere in the same land.
          at = this.placeNear(r, 1, 24) ?? this.freeTile(this.standing(), BASE_SPAN, this.landOf(r));
        } catch {
          // A full map keeps the old place rather than failing to load.
          continue;
        }
        this.deps.sql.exec(`UPDATE ${table} SET x = ?, y = ? WHERE ${key} = ?`, at.x, at.y, r.id);
      }
    }
  }

  /**
   * Empties the world for a new map: bases (placed again on the next visit), targets, HQs, marches and rallies, and this map's record of
   * liberations; a new terrain seed. Troops out on a march come home through the base's rescue rule. The server-wide liberations in D1
   * are closed on the next settle (D1 is async).
   */
  private startAfresh(): void {
    for (const table of ["map_bases", "npcs", "alliance_hqs", "ally_buildings", "marches", "rallies", "liberations"]) this.deps.sql.exec(`DELETE FROM ${table}`);
    this.neighbours?.clear();
    this.deps.sql.exec("DELETE FROM meta WHERE key = 'terrain_seed'");
    this.setMeta("close_liberations", 1);
    this.sitesCache = null;
    this.geographyCache = null;
    this.fortsCache = null;
    this.villagesCache = null;
    this.sightsCache = null;
  }

  /** The server name shown in snapshots; remembered from the first call that names it. */
  rememberName(name: string): void {
    if (this.meta("name") !== name) this.setMeta("name", name);
  }

  /**
   * Resolves everything due by `now` (never earlier than the last settle): arrivals in arrival order
   * (solo marches and rallies together), then returns, then NPC respawns, then the neighbours, who only stir while `watchers` look.
   */
  async settle(now: number, watchers: readonly string[] = []): Promise<MapEvent[]> {
    const t = Math.max(now, Number(this.meta("last_settled") ?? 0));
    const events: MapEvent[] = [];
    const server = this.meta("name");
    if (this.meta("close_liberations") !== null && server !== null) {
      // After a fresh map: the old regions' liberations end now (their ids mean other land on the new map).
      await this.deps.db.prepare("UPDATE liberations SET until_at = ? WHERE server = ? AND until_at IS NULL").bind(t, String(server)).run();
      this.deps.sql.exec("DELETE FROM meta WHERE key = 'close_liberations'");
      events.push(MAP_CHANGED);
    }
    for (const row of this.rows<MarchRow>("SELECT * FROM marches WHERE phase = 'pending' AND rally_id IS NULL AND depart_at <= ?", t - PENDING_TIMEOUT_MS)) {
      events.push(...(await this.resolvePending(row)));
    }
    events.push(...(await this.settleRegions(t)));
    events.push(...(await this.settleHarvests(t)));
    events.push(...(await this.settleAid(t)));
    for (;;) {
      const march = this.rows<MarchRow>("SELECT * FROM marches WHERE phase = 'outbound' AND rally_id IS NULL AND site_id IS NULL AND aid IS NULL AND arrive_at <= ? ORDER BY arrive_at, id LIMIT 1", t)[0];
      const rally = this.rows<RallyRow>("SELECT * FROM rallies WHERE status = 'open' AND arrive_at <= ? ORDER BY arrive_at, id LIMIT 1", t)[0];
      if (march === undefined && rally === undefined) break;
      if (march !== undefined && (rally === undefined || march.arrive_at <= rally.arrive_at)) events.push(...(await this.arrive(march)));
      else if (rally !== undefined) events.push(...(await this.arriveRally(rally, t)));
    }
    const back = this.rows<{ account_id: string }>("DELETE FROM marches WHERE phase = 'returning' AND return_at <= ? RETURNING account_id", t);
    for (const r of back) events.push({ type: "base_changed", accountId: r.account_id }, MAP_CHANGED);
    this.rows("DELETE FROM rallies WHERE status = 'done' AND return_at <= ? RETURNING id", t);
    const respawned = this.rows<NpcRow>("DELETE FROM npcs WHERE region_id IS NULL AND respawn_at IS NOT NULL AND respawn_at <= ? RETURNING id, level, x, y, region_id", t);
    if (respawned.length > 0) {
      const added = this.fillNpcs();
      events.push(this.neighbours === null ? MAP_CHANGED : { type: "neighbours_changed", gone: [], added });
    }
    if (this.neighbours !== null) {
      const stirred = await this.neighbours.settle(t, watchers);
      if (stirred.whole) events.push(MAP_CHANGED);
      else if (stirred.changed) events.push({ type: "neighbours_changed", gone: stirred.gone, added: stirred.added });
    }
    this.setMeta("last_settled", t);
    return events;
  }

  /** The map as the viewer sees it. Places their base first if they have none. `withGeography` adds the landmarks (the first load only). */
  view(viewer: MapViewer, now: number, withGeography = false): MapOp<MapSnapshot> {
    const known = this.touchPlayer(viewer);
    const placed = this.ensureBase(viewer, now);
    const gathered = placed.created && this.neighbours?.gather(now) === true;
    const snap = this.snapshot(viewer.accountId, now);
    return { value: withGeography ? { ...snap, geography: this.geographyWire() } : snap, events: known || placed.created || gathered ? [MAP_CHANGED] : [] };
  }

  private alliedViews(mine: string | null): Pick<MapSnapshot, "allied"> {
    const found = this.rows<AllyBuilding & { alliance_id: string; tag: string }>(
      "SELECT b.alliance_id, b.building, b.x, b.y, b.level, h.tag FROM ally_buildings b JOIN alliance_hqs h ON h.alliance_id = b.alliance_id ORDER BY b.alliance_id, b.building",
    );
    return found.length === 0 ? {} : { allied: found.map((b) => ({ building: b.building, x: b.x, y: b.y, level: b.level, tag: b.tag, mine: b.alliance_id === mine })) };
  }

  private hqViews(mine: string | null): MapSnapshot["hqs"] {
    return this.rows<{ alliance_id: string; tag: string; x: number; y: number; level: number }>("SELECT alliance_id, tag, x, y, level FROM alliance_hqs ORDER BY alliance_id").map((h) => ({
      level: h.level,
      tag: h.tag,
      x: h.x,
      y: h.y,
      mine: h.alliance_id === mine,
    }));
  }

  /** The map without a camp being placed for the viewer: nothing of it is theirs but their alliance's hall. */
  peek(viewerId: string, allianceId: string | null, now: number): MapSnapshot {
    const snap = this.snapshot(viewerId, now);
    return { ...snap, hqs: this.hqViews(allianceId), ...this.alliedViews(allianceId), geography: this.geographyWire() };
  }

  /** Sets the viewer's camp down on the first free one of `tiles`. Null when none of them is. */
  settleAt(viewer: MapViewer, tiles: readonly MapPoint[], now: number): MapOp<PlacedAt | null> {
    const open = this.openGround(viewer.accountId);
    const to = tiles.find(open) ?? (tiles.length === 1 && tiles[0] !== undefined ? this.nearest(tiles[0], open) : undefined);
    if (to === undefined) return { value: null, events: [] };
    this.touchPlayer(viewer);
    this.deps.sql.exec(
      "INSERT INTO map_bases (account_id, tag, x, y, created_at) VALUES (?, ?, ?, ?, ?) ON CONFLICT (account_id) DO UPDATE SET x = excluded.x, y = excluded.y",
      viewer.accountId, viewer.handle, to.x, to.y, now,
    );
    return { value: this.placed(to), events: [MAP_CHANGED] };
  }

  /** Whether a camp of this player (or tents, `span` squares across) may be set down on a tile. Their own old camp does not stand in the way. */
  private openGround(accountId: string, span = BASE_SPAN): (p: MapPoint) => boolean {
    return this.roomFor(span, this.standing({ account: accountId }), PLACEMENT_SPACING);
  }

  /** Whether something `span` squares across fits on a tile: on good ground, `gap` free tiles from everything in `taken`, and further from a fortress. */
  private roomFor(span: number, taken: readonly Footprint[], gap: number): (p: MapPoint) => boolean {
    const seed = Number(this.meta("terrain_seed"));
    return (p) => {
      const f = squaresOf(p, span);
      return baseSiteOk(seed, p.x, p.y) && groundOk(seed, f) && !this.underFortress(f) && taken.every((t) => footprintGap(t, f) >= gap);
    };
  }

  /** The free ground nearest to a tapped tile, in the same land: the map is full of targets, and a player should not have to look for the gap. */
  private nearest(p: MapPoint, open: (p: MapPoint) => boolean): MapPoint | undefined {
    const land = this.landOf(p);
    const near: MapPoint[] = [];
    for (let dy = -SETTLE_REACH; dy <= SETTLE_REACH; dy++) for (let dx = -SETTLE_REACH; dx <= SETTLE_REACH; dx++) near.push({ x: p.x + dx, y: p.y + dy });
    const far = (q: MapPoint): number => Math.hypot(q.x - p.x, q.y - p.y);
    return near.sort((a, b) => far(a) - far(b)).find((q) => isOnMap(q.x, q.y) && this.landOf(q) === land && open(q));
  }

  private outpostOf(accountId: string): MapPoint | null {
    return this.rows<MapPoint>("SELECT x, y FROM outposts WHERE account_id = ?", accountId)[0] ?? null;
  }

  /** Keeps the ground at `at` (or the nearest free ground) for the tents of the viewer's expedition. Null when there is none near. */
  pitch(viewer: MapViewer, at: MapPoint, now: number): MapOp<PlacedAt | null> {
    const open = this.openGround("", TENTS_SPAN);
    const to = open(at) ? at : this.nearest(at, open);
    if (to === undefined) return { value: null, events: [] };
    this.touchPlayer(viewer);
    this.deps.sql.exec("INSERT INTO outposts (account_id, x, y, created_at) VALUES (?, ?, ?, ?) ON CONFLICT (account_id) DO UPDATE SET x = excluded.x, y = excluded.y, created_at = excluded.created_at", viewer.accountId, to.x, to.y, now);
    return { value: this.placed(to), events: [MAP_CHANGED] };
  }

  /**
   * The expedition's fighters walk to their tents, or home from them: a march on the map for everyone to see. The tents are seen once they
   * are there (`created_at`), and come down as they leave.
   */
  walkTents(accountId: string, trip: TentsTrip): MapOp<null> {
    const { id, from, to, departAt, arriveAt } = trip;
    this.deps.sql.exec(
      `INSERT INTO marches (id, account_id, npc_id, npc_level, from_x, from_y, to_x, to_y, troops, seed, depart_at, arrive_at, return_at, phase)
       VALUES (?, ?, 'tents', 0, ?, ?, ?, ?, ?, 0, ?, ?, ?, 'returning')`,
      id, accountId, from.x, from.y, to.x, to.y, JSON.stringify(trip.troops), departAt, arriveAt, arriveAt,
    );
    if (trip.home) this.deps.sql.exec("DELETE FROM outposts WHERE account_id = ?", accountId);
    else this.deps.sql.exec("UPDATE outposts SET created_at = ? WHERE account_id = ?", arriveAt, accountId);
    return { value: null, events: [MAP_CHANGED] };
  }

  /** Takes the tents down: nobody came, or they have left. */
  strike(accountId: string): MapOp<boolean> {
    const gone = this.rows("DELETE FROM outposts WHERE account_id = ? RETURNING account_id", accountId).length > 0;
    return { value: gone, events: gone ? [MAP_CHANGED] : [] };
  }

  /** Spends the player's rare speed-up on one of their marches (rules: hastenMarch), TENTS for the expedition's. */
  async hasten(viewer: MapViewer, id: string, now: number): Promise<MapOp<MarchOrderAnswer>> {
    return this.order(viewer, now, (state) => {
      const r = hastenMarch(state, id, now, this.world());
      if (!r.ok) return r;
      const tents = id === TENTS ? r.state.expedition : undefined;
      return {
        ...r,
        then: () => {
          if (tents !== undefined) {
            const end = tents.homeAt ?? tents.arriveAt;
            this.deps.sql.exec("UPDATE marches SET depart_at = ?, arrive_at = ?, return_at = ? WHERE id = ? AND account_id = ?", tents.sentAt, end, end, tents.march ?? "", viewer.accountId);
            if (tents.homeAt === undefined) this.deps.sql.exec("UPDATE outposts SET created_at = ? WHERE account_id = ?", end, viewer.accountId);
          } else if (r.march !== null) this.moveMarchRow(r.march, viewer.accountId);
        },
      };
    });
  }

  /** Calls one of the player's marches back before it reaches its goal; a harvest at its site comes home with what it has. */
  async turn(viewer: MapViewer, id: string, now: number): Promise<MapOp<MarchOrderAnswer>> {
    const row = this.rows<MarchRow>("SELECT * FROM marches WHERE id = ? AND account_id = ?", id, viewer.accountId)[0];
    if (row !== undefined && row.site_id !== null && row.phase === "at_site") return this.recallHarvest(viewer, id, now);
    return this.order(viewer, now, (state) => {
      const r = turnMarch(state, id, now, this.world());
      if (!r.ok) return r;
      return {
        ...r,
        then: () => {
          this.moveMarchRow(r.march, viewer.accountId);
          // It goes for nothing any more: its site is free for others.
          this.deps.sql.exec("UPDATE marches SET phase = 'returning', site_id = NULL, aid = NULL WHERE id = ? AND account_id = ?", id, viewer.accountId);
        },
      };
    });
  }

  /** Changes the player's base by an order, in a compare-and-set, and then the map's own copy. */
  private async order(
    viewer: MapViewer,
    now: number,
    give: (state: BaseState) => { readonly ok: true; readonly state: BaseState; readonly then: () => void } | { readonly ok: false; readonly reason: MarchOrderBlockReason; readonly state: BaseState },
  ): Promise<MapOp<MarchOrderAnswer>> {
    for (let i = 0; i < CAS_ATTEMPTS; i++) {
      const stored = await loadBase(this.deps.db, viewer.accountId);
      if (stored === null) return { value: { ok: false, error: "not_found" }, events: [] };
      const r = give(stored.state);
      if (!r.ok) return { value: { ok: false, reason: r.reason, state: r.state }, events: [] };
      if (!(await saveBase(this.deps.db, viewer.accountId, r.state, stored.version, now))) continue;
      r.then();
      return { value: { ok: true, state: r.state }, events: [MAP_CHANGED] };
    }
    return { value: { ok: false, error: "conflict" }, events: [] };
  }

  private moveMarchRow(m: MarchState, accountId: string): void {
    this.deps.sql.exec("UPDATE marches SET depart_at = ?, arrive_at = ?, return_at = ?, leave_site_at = COALESCE(?, leave_site_at) WHERE id = ? AND account_id = ?", m.departAt, m.arriveAt, m.returnAt, m.leaveSiteAt ?? null, m.id, accountId);
  }

  private outpostViews(viewerId: string, now: number): Pick<MapSnapshot, "outposts"> {
    const found = this.rows<{ account_id: string; x: number; y: number; tag: string | null; alliance_tag: string | null; home: BackgroundId | null }>(
      "SELECT o.account_id, o.x, o.y, p.handle AS tag, p.alliance_tag, p.home FROM outposts o LEFT JOIN map_players p ON p.account_id = o.account_id WHERE o.created_at <= ? ORDER BY o.created_at, o.account_id",
      now,
    );
    return found.length === 0 ? {} : { outposts: found.map((o) => ({ tag: o.tag ?? "", x: o.x, y: o.y, mine: o.account_id === viewerId, alliance: o.alliance_tag, home: o.home ?? this.landOf(o) })) };
  }

  /** Records a change of name or alliance for a player (best-effort push from the Worker). */
  setAlliance(viewer: MapViewer): MapOp<null> {
    return { value: null, events: this.touchPlayer(viewer) ? [MAP_CHANGED] : [] };
  }

  snapshot(viewerId: string, now: number): MapSnapshot {
    const mine = this.rows<{ alliance_id: string | null }>("SELECT alliance_id FROM map_players WHERE account_id = ?", viewerId)[0]?.alliance_id ?? null;
    return {
      map: String(this.meta("name") ?? ""),
      terrainSeed: Number(this.meta("terrain_seed")),
      size: MAP_SIZE,
      bases: this.rows<{ account_id: string; tag: string; x: number; y: number; alliance_tag: string | null; look: number | null; home: BackgroundId | null }>(
        `SELECT b.account_id, COALESCE(p.handle, b.tag) AS tag, b.x, b.y, p.alliance_tag, p.look, p.home FROM map_bases b
         LEFT JOIN map_players p ON p.account_id = b.account_id ORDER BY b.created_at, b.account_id`,
      ).map((b) => ({ tag: b.tag, x: b.x, y: b.y, mine: b.account_id === viewerId, alliance: b.alliance_tag, ...(b.look === null ? {} : { look: b.look }), ...(b.home === null || b.home === this.landOf(b) ? {} : { home: b.home }) })),
      npcs: this.npcViews(),
      // The seed stays on the server until the battle is over.
      marches: this.rows<MarchRow>("SELECT * FROM marches WHERE phase != 'pending' ORDER BY depart_at, id").map((m) => ({
        id: m.id,
        mine: m.account_id === viewerId,
        from: { x: m.from_x, y: m.from_y },
        to: { x: m.to_x, y: m.to_y },
        departAt: m.depart_at,
        arriveAt: m.arrive_at,
        returnAt: m.return_at,
        ...(m.site_id === null ? {} : { siteId: m.site_id }),
        ...(m.leave_site_at === null ? {} : { leaveSiteAt: m.leave_site_at }),
        // Help for a village: no fight there. The leg is the same both ways, so the rest of the time is its stay.
        ...(m.aid == null ? {} : { aid: (JSON.parse(m.aid) as NonNullable<MarchState["aid"]>).need, leaveSiteAt: Math.max(m.arrive_at, m.return_at - (m.arrive_at - m.depart_at)) }),
        // One that leaves its goal as it "arrives" there, and holds no site, never got there.
        ...(m.site_id === null && m.leave_site_at !== null && m.leave_site_at === m.arrive_at ? { turned: true as const } : {}),
      })),
      sites: this.sitesView(viewerId),
      villages: this.villagesView(now),
      ...(this.neighbours === null ? {} : { neighbours: this.neighbours.view(now) }),
      zones: zonesOf(Number(this.meta("terrain_seed")), MAP_SIZE).map((z) => ({ id: z.id, x: z.x, y: z.y, radius: z.radius })),
      hqs: this.hqViews(mine),
      ...this.alliedViews(mine),
      ...this.outpostViews(viewerId, now),
      // Rallies are for the alliance that called them, nobody else.
      rallies: mine === null ? [] : this.rallyViews(mine, viewerId),
      liberations: this.liberationViews(),
      now,
    };
  }

  /** The targets standing now: all of them, or only those of `ids`. */
  npcViews(ids: readonly string[] | null = null): MapNpcView[] {
    const query = "SELECT id, level, x, y, region_id, camp_id, until FROM npcs WHERE respawn_at IS NULL";
    // A few are looked up one by one: reading the whole list for them would be paid at every beat of the neighbours.
    const found = ids === null ? this.rows<NpcRow>(`${query} ORDER BY id`) : [...new Set(ids)].sort().flatMap((id) => this.rows<NpcRow>(`${query} AND id = ?`, id));
    return found.map((n) => ({
      id: n.id,
      kind: npcLevel(n.level)?.kind ?? "patrol",
      level: n.level,
      x: n.x,
      y: n.y,
      region: n.region_id,
      ...(n.camp_id == null || n.until == null ? {} : { camp: n.camp_id, until: n.until }),
    }));
  }

  neighboursView(now: number): NeighboursView {
    return this.neighbours?.view(now) ?? { camps: [], marches: [] };
  }

  /**
   * The same map as `snapshot`, as JSON for many viewers at once. Nearly all of it is the same for everyone, so it is read and
   * written out once; for each viewer only what is theirs (their base, marches, sites, HQ and rallies) is put in its place.
   * The result is exactly `JSON.stringify(this.snapshot(viewerId, now))`.
   */
  snapshotWriter(now: number): (viewerId: string) => string {
    const shared = this.snapshot("", now);
    const owners = (query: string): string[] => this.rows<{ owner: string }>(query).map((r) => r.owner);
    const holders = new Map(this.rows<{ site_id: string; account_id: string }>("SELECT site_id, account_id FROM marches WHERE site_id IS NOT NULL").map((h) => [h.site_id, h.account_id]));
    const own = {
      bases: ownable(shared.bases, owners("SELECT account_id AS owner FROM map_bases ORDER BY created_at, account_id")),
      marches: ownable(shared.marches, owners("SELECT account_id AS owner FROM marches WHERE phase != 'pending' ORDER BY depart_at, id")),
      sites: ownable(shared.sites ?? [], (shared.sites ?? []).map((s) => holders.get(s.id) ?? "")),
      hqs: ownable(shared.hqs, owners("SELECT alliance_id AS owner FROM alliance_hqs ORDER BY alliance_id")),
      outposts: ownable(shared.outposts ?? [], this.rows<{ owner: string }>("SELECT account_id AS owner FROM outposts WHERE created_at <= ? ORDER BY created_at, account_id", now).map((r) => r.owner)),
      allied: ownable(shared.allied ?? [], owners("SELECT b.alliance_id AS owner FROM ally_buildings b JOIN alliance_hqs h ON h.alliance_id = b.alliance_id ORDER BY b.alliance_id, b.building")),
    };
    const alliances = new Map(this.rows<{ account_id: string; alliance_id: string | null }>("SELECT account_id, alliance_id FROM map_players").map((p) => [p.account_id, p.alliance_id]));
    const fixed = new Map(Object.entries(shared).map(([key, value]) => [key, JSON.stringify(value)]));
    return (viewerId) => {
      const alliance = alliances.get(viewerId) ?? null;
      const parts: string[] = [];
      for (const [key, json] of fixed) {
        let value = json;
        if (key === "bases" || key === "marches" || key === "sites" || key === "outposts") value = own[key](viewerId);
        else if ((key === "hqs" || key === "allied") && alliance !== null) value = own[key](alliance);
        else if (key === "rallies" && alliance !== null) value = JSON.stringify(this.rallyViews(alliance, viewerId));
        parts.push(`"${key}":${value}`);
      }
      return `{${parts.join(",")}}`;
    };
  }

  /**
   * Sends a march from the player's base to an NPC. The march row is written as
   * `pending` before the base, so a crash in between is cleaned up by `settle`. `heroes` is the loadout it takes, if any.
   */
  async sendMarch(viewer: MapViewer, npcId: string, troops: Troops, heroes: HeroLoadout | null, now: number, tactic: Tactic | null = null): Promise<MapOp<SendMarchResult>> {
    const events: MapEvent[] = [];
    if (this.touchPlayer(viewer)) events.push(MAP_CHANGED);
    const tents = viewer.tents === true ? this.outpostOf(viewer.accountId) : null;
    const placed = viewer.tents === true ? { at: tents ?? { x: 0, y: 0 }, created: false } : this.ensureBase(viewer, now);
    if (placed.created) events.push(MAP_CHANGED);
    const stored = await loadBase(this.deps.db, viewer.accountId);
    if (stored === null) return { value: { ok: false, error: "not_found" }, events };
    const npc = this.rows<NpcRow>("SELECT id, level, x, y, region_id FROM npcs WHERE id = ? AND respawn_at IS NULL", npcId)[0];
    const world = this.world();
    const advanced = advance(stored.state, now, world);
    if (viewer.tents === true && (tents === null || !expeditionStands(advanced.expedition, now))) return { value: { ok: false, reason: "no_expedition", state: advanced }, events };
    if (npc === undefined) return { value: { ok: false, reason: "target_gone", state: advanced }, events };
    if (npcLevel(npc.level)?.rallyOnly === true) return { value: { ok: false, reason: "rally_only", state: advanced }, events };
    const reason = checkMarch(advanced, troops, heroes, viewer.tents === true ? expeditionTroops(advanced) : advanced.troops);
    if (reason !== null) return { value: { ok: false, reason, state: advanced }, events };

    const id = this.deps.newId();
    // An expedition walks the ground its tents stand on, wherever the camp is.
    const { abroad: _camp, ...rest } = advanced;
    const walks = tents === null ? advanced : this.landOf(tents) === viewer.home ? rest : { ...rest, abroad: true as const };
    const speed = lessonBonus(walks, "march_speed") + (heroes === null ? 0 : heroStat(snapshotHeroes(advanced.heroes, heroes), "speed"));
    const timing = planMarch(placed.at, npc, troops, now, speed, tacticWaitMs(tactic ?? undefined));
    const march: Omit<MarchState, "outcome"> = { id, target: { npcId: npc.id, level: npc.level, x: npc.x, y: npc.y }, from: placed.at, troops, ...timing, ...(tactic === null ? {} : { tactic }), ...(viewer.tents === true ? { expedition: true as const } : {}) };
    this.insertMarchRow(march, viewer.accountId, this.randomU32(), null);
    const result = await this.commitMarch(viewer.accountId, stored, march, now, heroes, (s) => startMarch(s, march, now, world, heroes));
    return { value: result, events: result.ok ? [...events, MAP_CHANGED] : events };
  }

  /**
   * Starts a rally on an NPC for the viewer's alliance. The caller (the Worker) has checked that the viewer is an
   * officer or leader. Troops leave home now, with the rally's final timing: they gather, then march together.
   */
  async startRally(viewer: MapViewer, npcId: string, troops: Troops, gatherMs: number, now: number): Promise<MapOp<SendMarchResult>> {
    const events: MapEvent[] = [];
    if (this.touchPlayer(viewer)) events.push(MAP_CHANGED);
    const placed = this.ensureBase(viewer, now);
    if (placed.created) events.push(MAP_CHANGED);
    const stored = await loadBase(this.deps.db, viewer.accountId);
    if (stored === null) return { value: { ok: false, error: "not_found" }, events };
    const advanced = advance(stored.state, now, this.world());
    const refuse = (reason: SendMarchReason): MapOp<SendMarchResult> => ({ value: { ok: false, reason, state: advanced }, events });
    if (viewer.allianceId === null) return refuse("not_member");
    if (!isGatherOption(gatherMs)) return refuse("bad_gather");
    const npc = this.rows<NpcRow>("SELECT id, level, x, y, region_id FROM npcs WHERE id = ? AND respawn_at IS NULL", npcId)[0];
    if (npc === undefined) return refuse("target_gone");
    const reason = checkMarch(advanced, troops);
    if (reason !== null) return refuse(reason);

    const rallyId = this.deps.newId();
    const timing = rallyTiming(placed.at, npc, now + gatherMs);
    // The neighbours this player stood by before stand by them now, and so do the camps that keep a small alliance company.
    const companions = this.companions(viewer, viewer.companions ?? 0, now).map((c) => c.id);
    const friends = this.neighbours?.join(rallyId, npc, advanced, now, timing.arriveAt, companions) ?? [];
    this.deps.sql.exec(
      `INSERT INTO rallies (id, alliance_id, leader_handle, npc_id, npc_level, from_x, from_y, to_x, to_y, gather_until, arrive_at, return_at, seed, status, friends, force)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'open', ?, ?)`,
      rallyId, viewer.allianceId, viewer.handle, npc.id, npc.level, placed.at.x, placed.at.y, npc.x, npc.y, timing.departAt, timing.arriveAt, timing.returnAt, this.randomU32(),
      friends.length === 0 ? null : JSON.stringify(friends), viewer.force ?? null,
    );
    const march: Omit<MarchState, "outcome"> = { id: this.deps.newId(), target: { npcId: npc.id, level: npc.level, x: npc.x, y: npc.y }, from: placed.at, troops, rallyId, ...timing };
    this.insertMarchRow(march, viewer.accountId, 0, rallyId);
    const result = await this.commitMarch(viewer.accountId, stored, march, now, null);
    if (!result.ok) {
      this.deps.sql.exec("DELETE FROM rallies WHERE id = ?", rallyId);
      this.neighbours?.leave(rallyId);
    }
    return { value: result, events: result.ok ? [...events, MAP_CHANGED] : events };
  }

  /** Joins an open rally of the viewer's alliance with `troops`, which leave home now. */
  async joinRally(viewer: MapViewer, rallyId: string, troops: Troops, now: number): Promise<MapOp<SendMarchResult>> {
    const events: MapEvent[] = [];
    if (this.touchPlayer(viewer)) events.push(MAP_CHANGED);
    const placed = this.ensureBase(viewer, now);
    if (placed.created) events.push(MAP_CHANGED);
    const stored = await loadBase(this.deps.db, viewer.accountId);
    if (stored === null) return { value: { ok: false, error: "not_found" }, events };
    const advanced = advance(stored.state, now, this.world());
    const refuse = (reason: SendMarchReason): MapOp<SendMarchResult> => ({ value: { ok: false, reason, state: advanced }, events });
    if (viewer.allianceId === null) return refuse("not_member");
    const rally = this.rows<RallyRow>("SELECT * FROM rallies WHERE id = ? AND alliance_id = ?", rallyId, viewer.allianceId)[0];
    if (rally === undefined) return refuse("rally_gone");
    if (rally.status !== "open" || now >= rally.gather_until) return refuse("rally_closed");
    const count = this.rows<{ n: number }>("SELECT COUNT(*) AS n FROM marches WHERE rally_id = ?", rallyId)[0]?.n ?? 0;
    if (count >= this.rallyPlaces(viewer.allianceId)) return refuse("rally_full");
    if (this.rows("SELECT 1 FROM marches WHERE rally_id = ? AND account_id = ?", rallyId, viewer.accountId).length > 0) return refuse("already_in_rally");
    const reason = checkMarch(advanced, troops);
    if (reason !== null) return refuse(reason);

    const march: Omit<MarchState, "outcome"> = {
      id: this.deps.newId(),
      target: { npcId: rally.npc_id, level: rally.npc_level, x: rally.to_x, y: rally.to_y },
      from: placed.at,
      troops,
      rallyId,
      departAt: rally.gather_until,
      arriveAt: rally.arrive_at,
      returnAt: rally.return_at,
    };
    this.insertMarchRow(march, viewer.accountId, 0, rallyId);
    const result = await this.commitMarch(viewer.accountId, stored, march, now, null);
    return { value: result, events: result.ok ? [...events, MAP_CHANGED] : events };
  }

  /**
   * Sends a harvest march from the player's base to a resource site (docs/resource-sites-plan.md). The troops leave now,
   * reach the site, gather until full or until the window ends, and come home with the load. One march holds a site at a time.
   */
  async startHarvest(viewer: MapViewer, siteId: string, troops: Troops, now: number): Promise<MapOp<SendMarchResult>> {
    const events: MapEvent[] = [];
    if (this.touchPlayer(viewer)) events.push(MAP_CHANGED);
    const placed = this.ensureBase(viewer, now);
    if (placed.created) events.push(MAP_CHANGED);
    const stored = await loadBase(this.deps.db, viewer.accountId);
    if (stored === null) return { value: { ok: false, error: "not_found" }, events };
    const advanced = advance(stored.state, now, this.world());
    const refuse = (reason: SendMarchReason): MapOp<SendMarchResult> => ({ value: { ok: false, reason, state: advanced }, events });
    const site = this.visibleSites().find((s) => s.id === siteId);
    if (site === undefined) return refuse("no_such_site");
    const taken = new Set(this.rows<{ site_id: string }>("SELECT site_id FROM marches WHERE site_id IS NOT NULL").map((r) => r.site_id));
    const reason = checkHarvest(advanced, troops, site, taken);
    if (reason !== null) return refuse(reason);

    const leg = travelMs(placed.at, site, troops, lessonBonus(advanced, "march_speed"));
    const timing = harvestTiming(site, harvestCarry(troops, site, lessonBonus(advanced, "carry")), now + leg, leg);
    const march: Omit<MarchState, "outcome"> = {
      id: this.deps.newId(),
      target: { npcId: site.id, level: 0, x: site.x, y: site.y },
      from: placed.at,
      troops,
      siteId: site.id,
      departAt: now,
      arriveAt: timing.arriveAt,
      returnAt: timing.returnAt,
    };
    this.insertMarchRow(march, viewer.accountId, 0, null, timing.leaveSiteAt);
    const result = await this.commitMarch(viewer.accountId, stored, march, now, null);
    return { value: result, events: result.ok ? [...events, MAP_CHANGED] : events };
  }

  /**
   * Brings a harvest march home now: it leaves its site at `now` and is home one leg later. Refused before it has
   * arrived, and once its scheduled leave has passed. The load gathered so far goes to the base with the new return time.
   */
  async recallHarvest(viewer: MapViewer, marchId: string, now: number): Promise<MapOp<RecallHarvestResult>> {
    const events: MapEvent[] = [];
    if (this.touchPlayer(viewer)) events.push(MAP_CHANGED);
    const stored = await loadBase(this.deps.db, viewer.accountId);
    if (stored === null) return { value: { ok: false, error: "not_found" }, events };
    const advanced = advance(stored.state, now, this.world());
    const row = this.rows<MarchRow>("SELECT * FROM marches WHERE id = ? AND account_id = ?", marchId, viewer.accountId)[0];
    if (row === undefined) return { value: { ok: false, error: "not_found" }, events };
    const refuse = (reason: RecallHarvestReason): MapOp<RecallHarvestResult> => ({ value: { ok: false, reason, state: advanced }, events });
    if (row.site_id === null || row.leave_site_at === null) return refuse("not_harvest");
    const site = this.sites().find((s) => s.id === row.site_id);
    const timing = recallTiming(row.arrive_at, now, row.return_at - row.leave_site_at, site === undefined ? undefined : maxHarvestMs(site));
    if (!timing.ok) return refuse(timing.reason);
    if (now >= row.leave_site_at) return refuse("already_leaving");

    const saved = await this.writeHarvest(viewer.accountId, row.id, this.harvestOutcome(row, timing.leaveSiteAt, lessonBonus(advanced, "carry")), timing.returnAt, now);
    this.deps.sql.exec("UPDATE marches SET phase = 'returning', leave_site_at = ?, return_at = ? WHERE id = ?", timing.leaveSiteAt, timing.returnAt, row.id);
    return { value: { ok: true, state: advance(saved ?? advanced, now, this.world()) }, events: [...events, MAP_CHANGED] };
  }

  /**
   * Puts the viewer's alliance HQ on a tile. The Worker has checked that the viewer is the leader. A first
   * placement is free; moving it waits out HQ_MOVE_COOLDOWN_MS.
   */
  setHq(viewer: MapViewer, x: number, y: number, now: number): MapOp<HqResult> {
    if (viewer.allianceId === null || viewer.allianceTag === null) return { value: { ok: false, reason: "not_member" }, events: [] };
    const seed = Number(this.meta("terrain_seed"));
    if (!baseSiteOk(seed, x, y)) return { value: { ok: false, reason: "bad_tile" }, events: [] };
    const current = this.rows<{ moved_at: number }>("SELECT moved_at FROM alliance_hqs WHERE alliance_id = ?", viewer.allianceId)[0];
    if (current !== undefined && now - current.moved_at < HQ_MOVE_COOLDOWN_MS) return { value: { ok: false, reason: "hq_cooldown" }, events: [] };
    const ground = hqFootprint({ x, y });
    if (!groundOk(seed, ground)) return { value: { ok: false, reason: "bad_tile" }, events: [] };
    if (this.standing({ alliance: viewer.allianceId }).some((f) => footprintGap(f, ground) < BUILD_CLEARANCE) || this.underFortress(ground)) return { value: { ok: false, reason: "tile_taken" }, events: [] };
    this.deps.sql.exec(
      `INSERT INTO alliance_hqs (alliance_id, tag, x, y, moved_at) VALUES (?, ?, ?, ?, ?)
       ON CONFLICT (alliance_id) DO UPDATE SET x = excluded.x, y = excluded.y, moved_at = excluded.moved_at`,
      viewer.allianceId, viewer.allianceTag, x, y, now,
    );
    return { value: { ok: true, hq: { x, y } }, events: [MAP_CHANGED] };
  }

  hqOf(allianceId: string): HqPlace | null {
    const r = this.rows<HqPlace>("SELECT x, y, level, rally_places AS rallyPlaces FROM alliance_hqs WHERE alliance_id = ?", allianceId)[0];
    return r === undefined ? null : { x: r.x, y: r.y, level: r.level, rallyPlaces: r.rallyPlaces, buildings: buildingsKey(this.rows<AllyBuilding>("SELECT building, x, y, level FROM ally_buildings WHERE alliance_id = ?", allianceId)) };
  }

  /** The alliance's buildings changed: everyone sees them so, and nothing else is set down on their squares. */
  setBuildings(allianceId: string, list: readonly AllyBuilding[]): MapOp<null> {
    this.deps.sql.exec("DELETE FROM ally_buildings WHERE alliance_id = ?", allianceId);
    for (const b of list) this.deps.sql.exec("INSERT INTO ally_buildings (alliance_id, building, x, y, level) VALUES (?, ?, ?, ?, ?)", allianceId, b.building, b.x, b.y, b.level);
    return { value: null, events: [MAP_CHANGED] };
  }

  /** How many may march in one of the alliance's rallies. */
  private rallyPlaces(allianceId: string): number {
    return this.hqOf(allianceId)?.rallyPlaces ?? RALLY_MAX_PARTICIPANTS;
  }

  /** The alliance has come to `level`: everyone sees its headquarters so. `rallyPlaces` is how many its lessons let march together. */
  setHqLevel(allianceId: string, level: number, rallyPlaces: number): MapOp<null> {
    this.deps.sql.exec("UPDATE alliance_hqs SET rally_places = ? WHERE alliance_id = ? AND rally_places != ?", rallyPlaces, allianceId, rallyPlaces);
    const changed = this.rows("UPDATE alliance_hqs SET level = ? WHERE alliance_id = ? AND level != ? RETURNING alliance_id", level, allianceId, level).length > 0;
    return { value: null, events: changed ? [MAP_CHANGED] : [] };
  }

  /** Every alliance HQ on this map (alliance buildings read them to find the territory other alliances hold). */
  hqs(): { allianceId: string; x: number; y: number }[] {
    return this.rows<{ alliance_id: string; x: number; y: number }>("SELECT alliance_id, x, y FROM alliance_hqs ORDER BY alliance_id").map((r) => ({ allianceId: r.alliance_id, x: r.x, y: r.y }));
  }

  /** Alliances that have an HQ here, so the daily job can drop the ones whose alliance no longer exists. */
  hqAllianceIds(): string[] {
    return this.rows<{ alliance_id: string }>("SELECT alliance_id FROM alliance_hqs ORDER BY alliance_id").map((r) => r.alliance_id);
  }

  /** An alliance ended: its HQ leaves the map and its former members lose the tag. Rallies already out finish as they are. */
  removeAlliance(allianceId: string): MapOp<null> {
    this.deps.sql.exec("DELETE FROM ally_buildings WHERE alliance_id = ?", allianceId);
    const hq = this.rows("DELETE FROM alliance_hqs WHERE alliance_id = ? RETURNING alliance_id", allianceId).length;
    const players = this.rows("UPDATE map_players SET alliance_id = NULL, alliance_tag = NULL WHERE alliance_id = ? RETURNING account_id", allianceId).length;
    return { value: null, events: hq + players > 0 ? [MAP_CHANGED] : [] };
  }

  /** Drops deleted accounts' bases and marches from the map. */
  removeAccounts(ids: readonly string[]): MapOp<number> {
    let removed = 0;
    for (const id of ids) {
      removed += this.rows("DELETE FROM map_bases WHERE account_id = ? RETURNING account_id", id).length;
      this.deps.sql.exec("DELETE FROM marches WHERE account_id = ?", id);
      this.deps.sql.exec("DELETE FROM outposts WHERE account_id = ?", id);
      this.deps.sql.exec("DELETE FROM map_players WHERE account_id = ?", id);
    }
    this.deps.sql.exec("DELETE FROM rallies WHERE NOT EXISTS (SELECT 1 FROM marches WHERE marches.rally_id = rallies.id)");
    return { value: removed, events: removed > 0 ? [MAP_CHANGED] : [] };
  }

  /**
   * Game time of the next thing to resolve, or null if nothing is pending. Separate small queries rather than one
   * compound SELECT: a Durable Object's SQLite allows far fewer compound terms than Node's does.
   */
  nextDueAt(watchers: readonly string[] = []): number | null {
    const due = (query: string, ...bindings: number[]): number | null => this.rows<{ due: number | null }>(query, ...bindings)[0]?.due ?? null;
    const times = [
      due("SELECT MIN(arrive_at) AS due FROM marches WHERE phase = 'outbound'"),
      due("SELECT MIN(return_at) AS due FROM marches WHERE phase = 'returning'"),
      due("SELECT MIN(depart_at) + ? AS due FROM marches WHERE phase = 'pending' AND rally_id IS NULL", PENDING_TIMEOUT_MS),
      due("SELECT MIN(leave_site_at) AS due FROM marches WHERE site_id IS NOT NULL AND phase IN ('outbound', 'at_site')"),
      due("SELECT MIN(arrive_at) AS due FROM rallies WHERE status = 'open'"),
      due("SELECT MIN(held_until) AS due FROM liberations WHERE until_at IS NULL"),
      due("SELECT MIN(return_at) AS due FROM rallies WHERE status = 'done'"),
      due("SELECT MIN(respawn_at) AS due FROM npcs WHERE region_id IS NULL AND respawn_at IS NOT NULL"),
      // The neighbours' doings are gathered into beats, so a busy map does not wake at every step.
      this.beat(this.neighbours?.nextDueAt(watchers) ?? null),
    ].filter((t): t is number => t !== null);
    return times.length === 0 ? null : Math.min(...times);
  }

  private beat(due: number | null): number | null {
    return due === null ? null : Math.max(due, Number(this.meta("last_settled") ?? 0) + NEIGHBOUR_BEAT_MS);
  }

  /** Where the viewer's base is, placing it on a free tile of their own land first if needed. The handle is its public name. */
  ensureBase(viewer: MapViewer, now: number): { at: MapPoint; created: boolean } {
    const found = this.rows<{ x: number; y: number }>("SELECT x, y FROM map_bases WHERE account_id = ?", viewer.accountId)[0];
    if (found !== undefined) return { at: { x: found.x, y: found.y }, created: false };
    const at = this.freeTile(this.standing(), BASE_SPAN, viewer.home ?? null);
    this.deps.sql.exec("INSERT INTO map_bases (account_id, tag, x, y, created_at) VALUES (?, ?, ?, ?, ?)", viewer.accountId, viewer.handle, at.x, at.y, now);
    return { at, created: true };
  }

  /** Stores who the viewer is if that changed; true if it did. One read per call, a write only on change. */
  private touchPlayer(v: MapViewer): boolean {
    const r = this.rows<{ handle: string; alliance_id: string | null; alliance_tag: string | null; look: number | null; home: BackgroundId | null }>("SELECT handle, alliance_id, alliance_tag, look, home FROM map_players WHERE account_id = ?", v.accountId)[0];
    const look = v.look ?? r?.look ?? null;
    const home = v.home ?? r?.home ?? null;
    if (r !== undefined && r.handle === v.handle && r.alliance_id === v.allianceId && r.alliance_tag === v.allianceTag && r.look === look && r.home === home) return false;
    this.deps.sql.exec(
      `INSERT INTO map_players (account_id, handle, alliance_id, alliance_tag, look, home) VALUES (?, ?, ?, ?, ?, ?)
       ON CONFLICT (account_id) DO UPDATE SET handle = excluded.handle, alliance_id = excluded.alliance_id, alliance_tag = excluded.alliance_tag, look = excluded.look, home = excluded.home`,
      v.accountId, v.handle, v.allianceId, v.allianceTag, look, home,
    );
    return true;
  }

  private rallyViews(allianceId: string, viewerId: string): RallyView[] {
    return this.rows<RallyRow>("SELECT * FROM rallies WHERE alliance_id = ? AND status = 'open' ORDER BY gather_until, id", allianceId).map((r) => {
      const members = this.rows<{ account_id: string }>("SELECT account_id FROM marches WHERE rally_id = ? AND phase != 'returning'", r.id);
      return {
        id: r.id,
        leader: r.leader_handle,
        target: { npcId: r.npc_id, kind: npcLevel(r.npc_level)?.kind ?? "patrol", level: r.npc_level, x: r.to_x, y: r.to_y },
        gatherUntil: r.gather_until,
        arriveAt: r.arrive_at,
        returnAt: r.return_at,
        participants: members.length,
        maxParticipants: this.rallyPlaces(allianceId),
        joined: members.some((m) => m.account_id === viewerId),
        ...(r.friends === null ? {} : { friends: { camps: friendsOf(r).length, fighters: friendsOf(r).reduce((n, f) => n + f.infantry, 0) } }),
      };
    });
  }

  private insertMarchRow(m: Omit<MarchState, "outcome">, accountId: string, seed: number, rallyId: string | null, leaveSiteAt: number | null = null): void {
    this.deps.sql.exec(
      `INSERT INTO marches (id, account_id, npc_id, npc_level, from_x, from_y, to_x, to_y, troops, seed, depart_at, arrive_at, return_at, phase, rally_id, site_id, leave_site_at, aid, tactic)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'pending', ?, ?, ?, ?, ?)`,
      m.id, accountId, m.target.npcId, m.target.level, m.from.x, m.from.y, m.target.x, m.target.y, JSON.stringify(m.troops), seed, m.departAt, m.arriveAt, m.returnAt, rallyId,
      m.siteId ?? null, leaveSiteAt, m.aid === undefined ? null : JSON.stringify(m.aid), m.tactic ?? null,
    );
  }

  // --- Villages (docs/villages-plan.md) ---------------------------------------------------------------------------------

  /** Every village of the map (see `placeVillages`), cached for the life of this service. */
  private villages(): readonly MapVillage[] {
    if (this.villagesCache === null) this.villagesCache = placeVillages(Number(this.meta("terrain_seed")), this.geography(), this.sites());
    return this.villagesCache;
  }

  /** The villages a player can see and help: not those a base, HQ or NPC stands on (a world older than villages may hold some). */
  private visibleVillages(): MapVillage[] {
    const covered = new Set([...this.rows<MapPoint>("SELECT x, y FROM map_bases"), ...this.rows<MapPoint>("SELECT x, y FROM alliance_hqs"), ...this.rows<MapPoint>("SELECT x, y FROM npcs")].map((p) => `${p.x},${p.y}`));
    return this.villages().filter((v) => !covered.has(`${v.x},${v.y}`));
  }

  /** The village day at `t` on this server (a bare test map counts as the default background). */
  private villageDayAt(t: number): number {
    let bg = DEFAULT_BACKGROUND;
    try {
      bg = backgroundOfServer(String(this.meta("name") ?? ""));
    } catch {
      // an unnamed map
    }
    return villageDay(t, bg);
  }

  private needOf(v: MapVillage, day: number) {
    return villageNeed(Number(this.meta("terrain_seed")), v.id, day);
  }

  private villagesView(now: number): MapVillageView[] {
    const day = this.villageDayAt(now);
    return this.visibleVillages().map((v) => ({ id: v.id, kind: v.kind, x: v.x, y: v.y, need: this.needOf(v, day), day }));
  }

  /**
   * Sends an aid march answering a village's need today: the goods are paid now, the troops walk there (and stay a while for
   * labor), and on arrival the help is credited (`settleAid`). Protection is answered by beating a target near the village instead.
   */
  async sendAid(viewer: MapViewer, villageId: string, troops: Troops, now: number): Promise<MapOp<SendMarchResult>> {
    const events: MapEvent[] = [];
    if (this.touchPlayer(viewer)) events.push(MAP_CHANGED);
    const placed = this.ensureBase(viewer, now);
    if (placed.created) events.push(MAP_CHANGED);
    const stored = await loadBase(this.deps.db, viewer.accountId);
    if (stored === null) return { value: { ok: false, error: "not_found" }, events };
    const advanced = advance(stored.state, now, this.world());
    const refuse = (reason: SendMarchReason): MapOp<SendMarchResult> => ({ value: { ok: false, reason, state: advanced }, events });
    const village = this.visibleVillages().find((v) => v.id === villageId);
    if (village === undefined) return refuse("no_such_village");
    const day = this.villageDayAt(now);
    const need = this.needOf(village, day);
    const marchReason = checkMarch(advanced, troops);
    if (marchReason !== null) return refuse(marchReason);
    const aidReason = checkAid(advanced, village, need, troops, day, now);
    if (aidReason !== null) return refuse(aidReason);
    const { cost, stayMs } = aidPlan(need, trustLevelWith(advanced, village.id, now));
    const leg = travelMs(placed.at, village, troops, lessonBonus(advanced, "march_speed"));
    const march = {
      id: this.deps.newId(),
      target: { npcId: village.id, level: 0, x: village.x, y: village.y },
      from: placed.at,
      troops,
      departAt: now,
      arriveAt: now + leg,
      returnAt: now + leg + stayMs + leg,
      aid: { village: village.id, need, day, cost },
    };
    this.insertMarchRow(march, viewer.accountId, 0, null);
    const result = await this.commitMarch(viewer.accountId, stored, march, now, null, (s) => startAid(s, march, now, this.world()));
    return { value: result, events: result.ok ? [...events, MAP_CHANGED] : events };
  }

  /** Aid marches that have reached their village: the help is credited and the march starts home (after its stay, for labor). */
  private async settleAid(t: number): Promise<MapEvent[]> {
    const rows = this.rows<MarchRow & { aid: string }>("SELECT * FROM marches WHERE aid IS NOT NULL AND phase = 'outbound' AND arrive_at <= ? ORDER BY arrive_at, id", t);
    const events: MapEvent[] = [];
    for (const row of rows) {
      const aid = JSON.parse(row.aid) as NonNullable<MarchState["aid"]>;
      const village = this.villages().find((v) => v.id === aid.village);
      await this.writeBase(row.account_id, (state) => {
        const held = state.marches.find((m) => m.id === row.id);
        if (held === undefined || held.outcome !== null) return null;
        const help = village === undefined ? { state, credited: false } : recordHelp(state, village, aid.day, row.arrive_at);
        return settleMarch(help.state, row.id, aidOutcome(parseTroops(row.troops), aid.cost, help.credited)).state;
      }, row.arrive_at);
      this.deps.sql.exec("UPDATE marches SET phase = 'returning' WHERE id = ?", row.id);
      events.push(MAP_CHANGED, { type: "base_changed", accountId: row.account_id });
    }
    return events;
  }

  /** A victory near a village whose need today is protection answers it for the winner. */
  private async creditProtection(accountId: string, at: MapPoint, t: number): Promise<void> {
    const day = this.villageDayAt(t);
    const near = this.villages().filter((v) => Math.max(Math.abs(v.x - at.x), Math.abs(v.y - at.y)) <= PROTECTION_RADIUS && this.needOf(v, day) === "protection");
    if (near.length === 0) return;
    await this.writeBase(accountId, (state) => {
      let s = state;
      let changed = false;
      for (const v of near) {
        const r = recordHelp(s, v, day, t);
        s = r.state;
        changed = changed || r.credited;
      }
      return changed ? s : null;
    }, t);
  }

  /** Changes the player's base with `change` (null: nothing to do) in a compare-and-set, retried on a lost race. */
  private async writeBase(accountId: string, change: (state: BaseState) => BaseState | null, now: number): Promise<void> {
    const db = this.deps.db;
    for (let i = 0; i < CAS_ATTEMPTS; i++) {
      const stored = await loadBase(db, accountId);
      if (stored === null) return;
      const next = change(stored.state);
      if (next === null) return;
      const [save] = (await db.batch([saveBaseStatement(db, accountId, next, stored.version, now)])) as { meta: { changes: number } }[];
      if (save?.meta.changes === 1) return;
    }
    throw new Error(`base ${accountId} kept changing`);
  }

  /** The sites a player can see and send to: not those a base, HQ or stronghold stands on (live worlds may predate the site rule). */
  private visibleSites(): MapSite[] {
    const covered = new Set(
      [
        ...this.rows<MapPoint>("SELECT x, y FROM map_bases"),
        ...this.rows<MapPoint>("SELECT x, y FROM alliance_hqs"),
      ...this.rows<MapPoint>("SELECT x, y FROM outposts"),
        ...this.rows<MapPoint>("SELECT x, y FROM npcs WHERE region_id IS NOT NULL"),
      ].map((p) => `${p.x},${p.y}`),
    );
    return this.sites().filter((s) => !covered.has(`${s.x},${s.y}`));
  }

  /** The visible sites with their holder: `occupied` if any march holds it, `mine` if it is the viewer's. */
  private sitesView(viewerId: string): MapSiteView[] {
    const holders = this.rows<{ site_id: string; account_id: string }>("SELECT site_id, account_id FROM marches WHERE site_id IS NOT NULL");
    return this.visibleSites().map((s) => {
      const holder = holders.find((h) => h.site_id === s.id);
      return { id: s.id, kind: s.kind, level: s.level, x: s.x, y: s.y, occupied: holder !== undefined, mine: holder?.account_id === viewerId, zone: s.zone };
    });
  }

  /** A harvest's outcome as of `leaveAt`: the troops come home whole, carrying what the site gave up by then. */
  private harvestOutcome(row: MarchRow, leaveAt: number, carryBonus: number): MarchOutcome {
    const troops = parseTroops(row.troops);
    const site = this.sites().find((s) => s.id === row.site_id);
    const gained = site === undefined ? 0 : harvestedAt(site, harvestCarry(troops, site, carryBonus), row.arrive_at, leaveAt);
    const loot = site === undefined ? ZERO_RESOURCES : { ...ZERO_RESOURCES, [SITE_RESOURCE[site.kind]]: gained };
    return { result: "victory", survivors: troops, wounded: ZERO_TROOPS, lost: ZERO_TROOPS, loot };
  }

  /**
   * Writes a harvest's outcome onto the base's march (and, on a recall, its new return time) in one compare-and-set.
   * No battle report and no event awards: a harvest is not a fight. Idempotent: a march that already has an outcome is left
   * alone. Null if the base no longer holds the march (its rescue already brought the troops home).
   */
  private async writeHarvest(accountId: string, marchId: string, outcome: MarchOutcome, returnAt: number | null, now: number): Promise<BaseState | null> {
    const db = this.deps.db;
    for (let i = 0; i < CAS_ATTEMPTS; i++) {
      const stored = await loadBase(db, accountId);
      const held = stored?.state.marches.find((m) => m.id === marchId);
      if (stored === null || held === undefined) return null;
      if (held.outcome !== null) return stored.state;
      const state: BaseState = { ...stored.state, marches: stored.state.marches.map((m) => (m.id === marchId ? { ...m, outcome, returnAt: returnAt ?? m.returnAt } : m)) };
      const [save] = (await db.batch([saveBaseStatement(db, accountId, state, stored.version, now)])) as { meta: { changes: number } }[];
      if (save?.meta.changes === 1) return state;
    }
    throw new Error(`harvest ${marchId}: base kept changing`);
  }

  /**
   * Harvest marches: one that has reached its site is marked so; one whose window has ended (or was recalled) hands its
   * load to the base and starts home. Battle marches are not touched here.
   */
  private async settleHarvests(t: number): Promise<MapEvent[]> {
    const arrived = this.rows<{ id: string }>("UPDATE marches SET phase = 'at_site' WHERE site_id IS NOT NULL AND phase = 'outbound' AND arrive_at <= ? RETURNING id", t);
    const leaving = this.rows<MarchRow>("SELECT * FROM marches WHERE site_id IS NOT NULL AND phase = 'at_site' AND leave_site_at <= ? ORDER BY leave_site_at, id", t);
    for (const row of leaving) {
      const leaveAt = row.leave_site_at ?? row.arrive_at;
      // The weavers' carry lesson as the base has it now (lessons are only ever added, never lost).
      const owner = await loadBase(this.deps.db, row.account_id);
      const carryBonus = owner === null ? 0 : lessonBonus(owner.state, "carry");
      await this.writeHarvest(row.account_id, row.id, this.harvestOutcome(row, leaveAt, carryBonus), null, leaveAt);
      this.deps.sql.exec("UPDATE marches SET phase = 'returning' WHERE id = ?", row.id);
    }
    return arrived.length + leaving.length > 0 ? [MAP_CHANGED] : [];
  }

  /** Step two and three of sending: write the march into the base (compare-and-set), then mark the row live. */
  private async commitMarch(
    accountId: string,
    first: { state: BaseState; version: number },
    march: Omit<MarchState, "outcome">,
    now: number,
    heroes: HeroLoadout | null,
    start: (state: BaseState) => { ok: true; state: BaseState } | { ok: false; reason: SendMarchReason; state: BaseState } = (s) => startMarch(s, march, now, this.world(), heroes),
  ): Promise<SendMarchResult> {
    let base = first;
    for (let i = 0; i < CAS_ATTEMPTS; i++) {
      const r = start(base.state);
      if (!r.ok) {
        this.dropMarchRow(march.id);
        return r;
      }
      if (await saveBase(this.deps.db, accountId, r.state, base.version, now)) {
        // The row keeps the same heroes snapshot the base holds, so the battle uses the levels they left with.
        const snapshot = r.state.marches.find((m) => m.id === march.id)?.heroes;
        this.deps.sql.exec("UPDATE marches SET phase = 'outbound', heroes = ? WHERE id = ?", snapshot === undefined ? null : JSON.stringify(snapshot), march.id);
        return { ok: true, state: r.state };
      }
      const again = await loadBase(this.deps.db, accountId);
      if (again === null) break;
      base = again;
    }
    this.dropMarchRow(march.id);
    return { ok: false, error: "conflict" };
  }

  /** Removes a march row, and its rally if that was the rally's only member. */
  private dropMarchRow(id: string): void {
    const row = this.rows<{ rally_id: string | null }>("DELETE FROM marches WHERE id = ? RETURNING rally_id", id)[0];
    if (row?.rally_id != null && this.rows("DELETE FROM rallies WHERE id = ? AND NOT EXISTS (SELECT 1 FROM marches WHERE rally_id = ?) RETURNING id", row.rally_id, row.rally_id).length > 0) this.neighbours?.leave(row.rally_id);
  }

  private reportFor(
    m: { id: string; arrive_at: number; npc_level: number; to_x: number; to_y: number; heroes: string | null },
    sent: Troops,
    outcome: MarchOutcome,
    battle: ReturnType<typeof fightNpc>["battle"],
    seed: number,
  ): BattleReport {
    const def = npcLevel(m.npc_level);
    const heroes = parseMarchHeroes(m.heroes);
    const found = gearFound(m.id, m.npc_level, outcome.result);
    return {
      id: m.id,
      at: m.arrive_at,
      target: { kind: def?.kind ?? null, level: m.npc_level, x: m.to_x, y: m.to_y },
      result: outcome.result,
      sent,
      survivors: outcome.survivors,
      wounded: outcome.wounded,
      lost: outcome.lost,
      defenders: battle === null || def === null ? ZERO_TROOPS : def.defenders,
      defendersKilled: battle?.defenderKilled ?? ZERO_TROOPS,
      rounds: battle?.rounds.length ?? 0,
      loot: outcome.loot,
      seed: battle === null ? null : seed,
      ...(heroes === undefined ? {} : { heroes: loadoutIds(heroes) }),
      ...(found === null ? {} : { gear: found }),
    };
  }

  /** A solo battle on arrival: written to the base and the report in D1 first, then the map moves on. */
  private async arrive(row: MarchRow): Promise<MapEvent[]> {
    const troops = parseTroops(row.troops);
    const npc = this.rows<NpcRow>("SELECT id, level, x, y, region_id FROM npcs WHERE id = ? AND respawn_at IS NULL", row.npc_id)[0];
    const owner = await loadBase(this.deps.db, row.account_id);
    const tactic = row.tactic ?? undefined;
    const posture = postureOf(row.npc_id, npcLevel(row.npc_level)?.kind ?? "patrol");
    const heroes = combineModifiers(heroBattleModifier(parseMarchHeroes(row.heroes), tactic), combineModifiers(tacticModifier(tactic, posture), kindModifier(posture)));
    const modifier = combineModifiers(heroes, owner === null ? NO_BATTLE_MODIFIER : veteranModifier(owner.state, troops.infantry));
    const { outcome, battle } = npc === undefined ? { outcome: targetGone(troops), battle: null } : fightNpc(troops, npc.level, row.seed, modifier);
    const report: BattleReport = { ...this.reportFor(row, troops, outcome, battle, row.seed), ...(tactic === undefined || battle === null ? {} : { tactic, posture }) };
    const delivered = await this.deliverOutcome(row.account_id, row.id, outcome, report, row.arrive_at);
    // The battle is deterministic, so if we crash before this point a retry writes the same result.
    if (npc !== undefined && outcome.result === "victory") {
      const saved = this.neighbours?.rescued(npc.id, row.arrive_at) ?? null;
      if (saved !== null) await this.thank(row.account_id, row.id, saved, npc.level, row.arrive_at);
      this.deps.sql.exec("UPDATE npcs SET respawn_at = ? WHERE id = ?", row.arrive_at + NPC_RESPAWN_MS, npc.id);
      this.holdRegion(npc, row.arrive_at);
      if (delivered !== null) await this.creditProtection(row.account_id, npc, row.arrive_at);
      const winner = this.rows<{ handle: string; alliance_id: string | null }>("SELECT handle, alliance_id FROM map_players WHERE account_id = ?", row.account_id)[0];
      if (winner !== undefined && winner.alliance_id !== null) {
        await this.watchLanterns(winner.alliance_id, row.id, npc, row.arrive_at);
        if (npc.level >= CHEST_FROM_LEVEL) await this.leaveChest(winner.alliance_id, "post", row.id, npc.level, winner.handle, row.arrive_at);
      }
    }
    this.deps.sql.exec("UPDATE marches SET phase = 'returning' WHERE id = ?", row.id);
    const events: MapEvent[] = [MAP_CHANGED];
    if (delivered !== null) events.push({ type: "report", accountId: row.account_id, report: delivered }, { type: "base_changed", accountId: row.account_id });
    return events;
  }

  /** A rally's one battle with everyone's troops; each participant gets their exact share and their own report. */
  private async arriveRally(rally: RallyRow, t: number): Promise<MapEvent[]> {
    for (const p of this.rows<MarchRow>("SELECT * FROM marches WHERE rally_id = ? AND phase = 'pending'", rally.id)) await this.resolvePending(p);
    const rows = this.rows<MarchRow>("SELECT * FROM marches WHERE rally_id = ? AND phase = 'outbound' ORDER BY id", rally.id);
    const events: MapEvent[] = [MAP_CHANGED];
    if (rows.length > 0) {
      const parts = [...rows.map((r) => ({ id: r.id, troops: parseTroops(r.troops) })), ...friendsOf(rally).map((f) => ({ id: f.id, troops: { ...ZERO_TROOPS, infantry: f.infantry } }))];
      const npc = this.rows<NpcRow>("SELECT id, level, x, y, region_id FROM npcs WHERE id = ? AND respawn_at IS NULL", rally.npc_id)[0];
      const fought = npc === undefined ? null : resolveRally(parts, npc.level, rally.seed, combineModifiers({ ...NO_BATTLE_MODIFIER, attack: mapTroops(() => 1 + (rally.force ?? 0)) }, kindModifier(postureOf(npc.id, npcLevel(npc.level)?.kind ?? "patrol"))));
      for (const row of rows) {
        const troops = parseTroops(row.troops);
        const outcome = fought?.shares.find((s) => s.id === row.id)?.outcome ?? targetGone(troops);
        const report = this.reportFor({ ...row, arrive_at: rally.arrive_at }, troops, outcome, fought?.battle ?? null, rally.seed);
        const told = await this.deliverOutcome(row.account_id, row.id, outcome, report, rally.arrive_at);
        if (told !== null) {
          events.push({ type: "report", accountId: row.account_id, report: told }, { type: "base_changed", accountId: row.account_id });
        }
      }
      if (npc !== undefined && fought?.outcome.result === "victory") {
        const saved = this.neighbours?.rescued(npc.id, rally.arrive_at) ?? null;
        if (saved !== null) for (const row of rows) await this.thank(row.account_id, row.id, saved, npc.level, rally.arrive_at);
        if (npc.region_id !== null) {
          await this.liberate(npc.region_id, npc, rally.alliance_id, t);
          for (const row of rows) await this.writeBase(row.account_id, (s) => addParcel(s, { id: `fortress:${rally.id}`, from: "fortress", at: rally.arrive_at, reward: FORTRESS_PARCEL }), rally.arrive_at);
        } else this.deps.sql.exec("UPDATE npcs SET respawn_at = ? WHERE id = ?", rally.arrive_at + NPC_RESPAWN_MS, npc.id);
        // A won rally adds donation points to its alliance's treasury (D1; idempotent per rally).
        await this.deps.db.batch(rallyWinStatements(this.deps.db, String(this.meta("name") ?? ""), rally.alliance_id, rally.id, ALLIANCE_RALLY_WIN_POINTS, t));
        await this.watchLanterns(rally.alliance_id, rally.id, npc, rally.arrive_at);
        await this.leaveChest(rally.alliance_id, npc.region_id === null ? "rally" : "fortress", rally.id, npc.level, rally.leader_handle, rally.arrive_at);
      }
    }
    this.deps.sql.exec("UPDATE marches SET phase = 'returning' WHERE rally_id = ? AND phase = 'outbound'", rally.id);
    this.deps.sql.exec("UPDATE rallies SET status = 'done' WHERE id = ?", rally.id);
    return events;
  }

  /** A victory near a lantern post of the winner's alliance helps to hold it (D1; idempotent per win). */
  private async watchLanterns(allianceId: string, id: string, at: MapPoint, now: number): Promise<void> {
    await this.deps.db.batch([lanternWinStatement(this.deps.db, { id, allianceId, x: at.x, y: at.y, at: now })]);
  }

  /** A chest for every member of the winner's alliance (D1; idempotent per win). */
  private async leaveChest(allianceId: string, kind: ChestKind, id: string, level: number, handle: string, at: number): Promise<void> {
    await this.deps.db.batch([chestStatement(this.deps.db, { id, allianceId, kind, level, handle, at })]);
  }

  /** The computer-run camps that keep the viewer's alliance company: the `count` nearest to its headquarters, or to the viewer's camp without one. */
  companions(viewer: Pick<MapViewer, "accountId" | "allianceId">, count: number, now: number): (CompanionView & { readonly id: string })[] {
    if (this.neighbours === null || count <= 0 || viewer.allianceId === null) return [];
    const at = this.hqOf(viewer.allianceId) ?? this.baseOf(viewer.accountId);
    return at === null ? [] : this.neighbours.nearest(at, count, now);
  }

  /** Where the account's camp stands, or null before it has one. */
  baseOf(accountId: string): MapPoint | null {
    const b = this.rows<MapPoint>("SELECT x, y FROM map_bases WHERE account_id = ?", accountId)[0];
    return b === undefined ? null : { x: b.x, y: b.y };
  }

  /** A neighbour's thanks: a parcel, and one more reason to stand by this player. Once per march. */
  private async thank(accountId: string, marchId: string, camp: { camp: number; ally: number }, level: number, at: number): Promise<void> {
    const id = `thanks:${marchId}`;
    await this.writeBase(
      accountId,
      (s) => (giftsOf(s).parcels.some((p) => p.id === id) ? null : befriend(addParcel(s, { id, from: "neighbour", camp: camp.camp, ally: camp.ally, at, reward: thanksFor(level) }), camp.ally)),
      at,
    );
  }

  /**
   * Records the outcome on the player's base and stores the report, in one D1 batch.
   * Idempotent. Returns the report as told to the player (with their first win at this level). Null if the base or the march is gone (deleted account, or the base's
   * rescue rule already brought the troops home); then nothing is written.
   */
  private async deliverOutcome(accountId: string, marchId: string, outcome: MarchOutcome, report: BattleReport, now: number): Promise<BattleReport | null> {
    const db = this.deps.db;
    for (let i = 0; i < CAS_ATTEMPTS; i++) {
      const stored = await loadBase(db, accountId);
      if (stored === null || !stored.state.marches.some((m) => m.id === marchId)) return null;
      const settled = settleMarch(stored.state, marchId, outcome);
      const told: BattleReport = isFirstWin(stored.state, marchId, outcome) ? { ...report, firstWin: true } : report;
      // Event scores and pass XP are award rows keyed by (march, key), INSERT OR IGNORE: a retry or a lost compare-and-set
      // below can run these statements again and they still count once.
      const awards = awardStatements(db, accountId, String(this.meta("name") ?? ""), report);
      if (!settled.changed) {
        await db.batch([insertReport(db, accountId, told), ...awards]);
        return told;
      }
      const [save] = (await db.batch([saveBaseStatement(db, accountId, settled.state, stored.version, now), insertReport(db, accountId, told), ...awards])) as {
        meta: { changes: number };
      }[];
      if (save?.meta.changes === 1) return told;
    }
    throw new Error(`march ${marchId}: base kept changing`);
  }

  /** A pending march whose base write may or may not have happened: keep it if the base has it. */
  private async resolvePending(row: MarchRow): Promise<MapEvent[]> {
    const stored = await loadBase(this.deps.db, row.account_id);
    if (stored !== null && stored.state.marches.some((m) => m.id === row.id)) {
      this.deps.sql.exec("UPDATE marches SET phase = 'outbound' WHERE id = ?", row.id);
      return [MAP_CHANGED];
    }
    this.dropMarchRow(row.id);
    return [];
  }

  private liberationViews(): LiberationView[] {
    return this.rows<{ region: number; alliance_id: string | null; from_at: number; until_at: number | null; held_until: number | null; ally: number | null }>("SELECT region, alliance_id, from_at, until_at, held_until, ally FROM liberations ORDER BY from_at, region").map((l) => ({
      region: l.region,
      from: l.from_at,
      until: l.until_at,
      heldUntil: l.until_at === null ? l.held_until : null,
      ...(l.until_at === null ? this.fortressAt(l.region) : {}),
      ...(l.ally === null ? {} : { ally: l.ally }),
      alliance: l.ally !== null ? (NEIGHBOUR_ALLIES[l.ally]?.tag ?? null) : l.alliance_id === null ? null : (this.rows<{ alliance_tag: string }>("SELECT alliance_tag FROM map_players WHERE alliance_id = ? AND alliance_tag IS NOT NULL LIMIT 1", l.alliance_id)[0]?.alliance_tag ?? null),
    }));
  }

  private fortressAt(region: number): { at?: MapPoint } {
    const at = this.rows<MapPoint>("SELECT x, y FROM npcs WHERE region_id = ? AND respawn_at IS NOT NULL", region)[0];
    return at === undefined ? {} : { at: { x: at.x, y: at.y } };
  }

  /** The regions held, as the production rules read them. */
  private world(): World {
    return { liberations: this.rows<{ region: number; from_at: number; until_at: number | null }>("SELECT region, from_at, until_at FROM liberations").map((l) => ({ region: l.region, from: l.from_at, until: l.until_at })) };
  }

  /**
   * Records a cleared stronghold's region as liberated, stamped with `t` (when the map records it, never
   * earlier: bases already settled past `t` must not be paid for time before it). D1 first, so the Worker never
   * lags the map; both writes are idempotent, so a retry after a crash changes nothing. A computer-run alliance (`ally`) has no
   * territory in D1 for it to join.
   */
  private async liberate(region: number, npc: NpcRow, allianceId: string | null, t: number, ally: number | null = null): Promise<void> {
    const server = String(this.meta("name") ?? "");
    await openLiberation(this.deps.db, server, region, allianceId, t);
    // The captured zone joins the alliance's territory, around the stronghold's tile (D1; idempotent).
    if (allianceId !== null) await openZone(this.deps.db, server, allianceId, region, npc.x, npc.y, t);
    this.deps.sql.exec(
      "INSERT INTO liberations (region, alliance_id, from_at, until_at, held_until, ally) SELECT ?, ?, ?, NULL, ?, ? WHERE NOT EXISTS (SELECT 1 FROM liberations WHERE region = ? AND until_at IS NULL)",
      region, allianceId, t, t + LIBERATION_HOLD_MS, ally, region,
    );
    this.deps.sql.exec("UPDATE npcs SET respawn_at = ? WHERE id = ?", STRONGHOLD_DOWN, npc.id);
  }

  /**
   * Zones go back to the Iron Crown: each liberation the alliance holds (all of them, or only `regions`) ends at `t`, its
   * stronghold comes back up, and the zone leaves the alliance's territory. D1 first, then the map; both are idempotent.
   * An alliance that ends calls this with no `regions`; an HQ move passes the zones it cut off.
   */
  async releaseZones(allianceId: string, regions: readonly number[] | null, t: number): Promise<MapOp<number>> {
    const held = this.rows<{ region: number }>("SELECT region FROM liberations WHERE alliance_id = ? AND until_at IS NULL ORDER BY region", allianceId)
      .map((r) => r.region)
      .filter((r) => regions === null || regions.includes(r));
    for (const region of held) await this.closeRegion(region, t);
    return { value: held.length, events: held.length > 0 ? [MAP_CHANGED] : [] };
  }

  /** Ends a region's liberation at `t`. D1 first, then the map; both are idempotent. */
  private async closeRegion(region: number, t: number): Promise<void> {
    const server = String(this.meta("name") ?? "");
    await closeLiberation(this.deps.db, server, region, t);
    await dropZoneStatement(this.deps.db, server, region).run();
    this.deps.sql.exec("UPDATE liberations SET until_at = ? WHERE region = ? AND until_at IS NULL", t, region);
    this.deps.sql.exec("UPDATE npcs SET respawn_at = NULL WHERE region_id = ? AND respawn_at = ?", region, STRONGHOLD_DOWN);
  }

  /** A victory at `at` inside a free region keeps the army away longer (LIBERATION_HOLD_PER_WIN_MS, up to LIBERATION_HOLD_MS ahead). */
  private holdRegion(where: MapPoint, at: number): void {
    const region = regionAt(Number(this.meta("terrain_seed")), where.x, where.y);
    this.deps.sql.exec(
      "UPDATE liberations SET held_until = MIN(MAX(held_until, ?) + ?, ?) WHERE region = ? AND until_at IS NULL AND held_until IS NOT NULL",
      at, LIBERATION_HOLD_PER_WIN_MS, at + LIBERATION_HOLD_MS, region,
    );
  }

  /** The army takes back the regions nobody fought for. A region freed before it struck back starts its time now. */
  private async settleRegions(t: number): Promise<MapEvent[]> {
    this.deps.sql.exec("UPDATE liberations SET held_until = ? WHERE until_at IS NULL AND held_until IS NULL", t + LIBERATION_HOLD_MS);
    // A new season finds the whole country occupied again. What was freed since it began stays free.
    const running = seasonAt(t);
    if (running !== null) {
      for (const { region } of this.rows<{ region: number }>("SELECT region FROM liberations WHERE until_at IS NULL AND from_at < ? ORDER BY region", running.startsAt)) this.deps.sql.exec("UPDATE liberations SET held_until = ? WHERE region = ? AND until_at IS NULL", t, region);
    }
    const lost = this.rows<{ region: number }>("SELECT region FROM liberations WHERE until_at IS NULL AND held_until <= ? ORDER BY region", t);
    for (const { region } of lost) await this.closeRegion(region, t);
    return lost.length > 0 ? [MAP_CHANGED] : [];
  }

  /**
   * Carries the viewer's camp to a free place nearby (an army sweep is coming, src/sweep.ts in the rules). Marches already out keep the
   * way they were given and come home to the new place.
   */
  moveBase(viewer: MapViewer, now: number): MapOp<PlacedAt> {
    const { at } = this.ensureBase(viewer, now);
    const taken = this.standing();
    const free = this.roomFor(BASE_SPAN, taken, PLACEMENT_SPACING);
    // It hides in the land it is in: nobody is chased over a border.
    const land = this.landOf(at);
    const near: MapPoint[] = [];
    for (let y = at.y - MOVE_REACH; y <= at.y + MOVE_REACH; y++) {
      for (let x = at.x - MOVE_REACH; x <= at.x + MOVE_REACH; x++) {
        if (Math.max(Math.abs(x - at.x), Math.abs(y - at.y)) >= MOVE_LEAST && free({ x, y }) && this.landOf({ x, y }) === land) near.push({ x, y });
      }
    }
    const to = near.length > 0 ? near[Math.floor(this.deps.random() * near.length)]! : this.freeTile(taken, BASE_SPAN, land);
    this.deps.sql.exec("UPDATE map_bases SET x = ?, y = ? WHERE account_id = ?", to.x, to.y, viewer.accountId);
    return { value: this.placed(to), events: [MAP_CHANGED] };
  }

  /** What a fortress must keep clear of: every square of everything but the roaming targets, which make room for it (`clearGround`). */
  private besideFortress(): MapPoint[] {
    return this.standing({ npcs: true, sights: true }).flatMap((f) => footprintTiles(f));
  }

  /** One fortress per region, at the tile `strongholdTile` picks. Idempotent. */
  private ensureStrongholds(): void {
    const seed = Number(this.meta("terrain_seed"));
    const have = new Set(this.rows<{ region_id: number }>("SELECT region_id FROM npcs WHERE region_id IS NOT NULL").map((r) => r.region_id));
    const missing = regionsOf(seed).filter((r) => !have.has(r.id));
    if (missing.length === 0) return;
    this.fortsCache = null;
    const taken = this.besideFortress();
    for (const { id } of missing) {
      const at = strongholdTile(seed, id, taken, STRONGHOLD_SPACING);
      if (at === null) continue;
      taken.push(...footprintTiles(squaresOf(at, STRONGHOLD_SPAN)));
      const held = this.rows("SELECT 1 FROM liberations WHERE region = ? AND until_at IS NULL", id).length > 0;
      this.deps.sql.exec("INSERT INTO npcs (id, level, x, y, respawn_at, region_id) VALUES (?, ?, ?, ?, ?, ?)", this.deps.newId(), STRONGHOLD_LEVEL, at.x, at.y, held ? STRONGHOLD_DOWN : null, id);
    }
  }

  /**
   * Fortresses grew from a post on one tile to the largest thing on the map: once, each one moves to ground that holds it whole. One in the
   * movement's hands, or that a rally is marching on, stays where it is.
   */
  private moveStrongholds(): void {
    if (this.meta("fortress_ground") !== null) return;
    this.deps.sql.exec(
      "DELETE FROM npcs WHERE region_id IS NOT NULL AND respawn_at IS NULL AND id NOT IN (SELECT npc_id FROM marches) AND id NOT IN (SELECT npc_id FROM rallies WHERE status = 'open')",
    );
    this.fortsCache = null;
    this.setMeta("fortress_ground", 1);
  }

  /**
   * Roaming targets that stand in the water, or whose squares touch a fortress's ground or anything else's, go; others take their place elsewhere.
   * One somebody is marching on stays, and the answer is false.
   */
  private clearGround(): boolean {
    const seed = Number(this.meta("terrain_seed"));
    const wanted = new Set(this.rows<{ npc_id: string }>("SELECT npc_id FROM marches UNION SELECT npc_id FROM rallies").map((r) => r.npc_id));
    const kept = this.standing({ npcs: true });
    let clear = true;
    // Those that must stay have their ground first; then the strongest, which are the fewest and the largest.
    const all = this.rows<NpcRow>("SELECT id, level, x, y, region_id FROM npcs WHERE region_id IS NULL AND camp_id IS NULL ORDER BY level DESC, id");
    for (const n of [...all.filter((n) => wanted.has(n.id)), ...all.filter((n) => !wanted.has(n.id))]) {
      const f = npcFootprint(n);
      const fits = baseSiteOk(seed, n.x, n.y) && groundOk(seed, f) && !this.underFortress(f) && kept.every((k) => footprintGap(k, f) >= PLACEMENT_SPACING);
      if (fits || wanted.has(n.id)) kept.push(f);
      else this.deps.sql.exec("DELETE FROM npcs WHERE id = ?", n.id);
      clear = clear && (fits || !wanted.has(n.id));
    }
    return clear;
  }

  /** Whether these squares lie on or close to the ground of a region's fortress. */
  private underFortress(f: Footprint): boolean {
    this.fortsCache ??= this.rows<MapPoint>("SELECT x, y FROM npcs WHERE region_id IS NOT NULL").map((p) => squaresOf(p, STRONGHOLD_SPAN));
    return this.fortsCache.some((fort) => footprintGap(fort, f) < STRONGHOLD_CLEARANCE);
  }

  /** A free place for something `span` squares across, `least` to `reach` tiles from `at` (anywhere on the map without `at`), or null. */
  private placeNear(at: MapPoint | null, least: number, reach: number, span = BASE_SPAN): MapPoint | null {
    const free = this.roomFor(span, this.standing(), PLACEMENT_SPACING);
    for (let i = 0; i < 160; i++) {
      const x = at === null ? Math.floor(this.deps.random() * MAP_SIZE) : at.x - reach + Math.floor(this.deps.random() * (2 * reach + 1));
      const y = at === null ? Math.floor(this.deps.random() * MAP_SIZE) : at.y - reach + Math.floor(this.deps.random() * (2 * reach + 1));
      if (at !== null && Math.max(Math.abs(x - at.x), Math.abs(y - at.y)) < least) continue;
      if (free({ x, y })) return { x, y };
    }
    return null;
  }

  /**
   * A map filled under older counts holds more targets of the first levels than NPC_COUNT_BY_LEVEL wants: the surplus leaves, so the higher
   * levels have room. One that somebody is marching on stays; it goes the next time the map loads, or when it is beaten, and the answer is false.
   */
  private thinNpcs(): boolean {
    const count = this.countByLevel();
    NPC_COUNT_BY_LEVEL.forEach((target, i) => {
      const have = count.get(i + 1) ?? 0;
      if (have <= target) return;
      this.deps.sql.exec(
        `DELETE FROM npcs WHERE id IN (SELECT id FROM npcs WHERE level = ? AND region_id IS NULL AND camp_id IS NULL
           AND id NOT IN (SELECT npc_id FROM marches) AND id NOT IN (SELECT npc_id FROM rallies) ORDER BY id LIMIT ?)`,
        i + 1, have - target,
      );
    });
    const left = this.countByLevel();
    return NPC_COUNT_BY_LEVEL.every((target, i) => (left.get(i + 1) ?? 0) <= target);
  }

  /** How many roaming targets there are of each level: one read of the list, not one for each level. */
  private countByLevel(): Map<number, number> {
    return new Map(this.rows<{ level: number; n: number }>("SELECT level, COUNT(*) AS n FROM npcs WHERE region_id IS NULL AND camp_id IS NULL GROUP BY level").map((r) => [r.level, r.n]));
  }

  /** Tops up live roaming NPCs to the target count per level, on free tiles. Returns the ids of the new ones. */
  private fillNpcs(): string[] {
    const added: string[] = [];
    // One list for the whole fill (a full map places hundreds), kept up to date as targets go down.
    const taken = this.standing();
    const count = this.countByLevel();
    NPC_COUNT_BY_LEVEL.forEach((target, i) => {
      const level = i + 1;
      const have = count.get(level) ?? 0;
      for (let k = have; k < target; k++) {
        const at = this.freeTile(taken, npcSpan(level));
        taken.push(npcFootprint({ ...at, level }));
        const id = this.deps.newId();
        added.push(id);
        this.deps.sql.exec("INSERT INTO npcs (id, level, x, y, respawn_at, region_id) VALUES (?, ?, ?, ?, NULL, NULL)", id, level, at.x, at.y);
      }
    });
    return added;
  }

  /** The map's landmarks (`geographyOf`), cached for the life of this service: the road search is the dearest thing on the map. */
  private geography(): Geography {
    if (this.geographyCache === null) this.geographyCache = geographyOf(Number(this.meta("terrain_seed")), MAP_SIZE);
    return this.geographyCache;
  }

  private geographyWire(): MapGeographyWire {
    const flat = (path: readonly MapPoint[]): number[] => path.flatMap((t) => [t.x, t.y]);
    const g = this.geography();
    return { wadis: g.wadis.map(flat), roads: g.roads.map(flat), oases: flat(g.oases), lagoon: flat(g.lagoon), sights: this.sights() };
  }

  /** Every resource site of the map (see `placeSites`), cached for the life of this service. */
  private sites(): readonly MapSite[] {
    if (this.sitesCache === null) this.sitesCache = placeSites(Number(this.meta("terrain_seed")), this.geography());
    return this.sitesCache;
  }

  /** The sights inland (`placeSights`): worked out in `upkeep`, once the fortresses stand, and kept. */
  private sights(): readonly MapSight[] {
    this.sightsCache ??= JSON.parse(String(this.meta("sights") ?? "[]")) as MapSight[];
    return this.sightsCache;
  }

  private setSights(): void {
    const forts = this.rows<MapPoint>("SELECT x, y FROM npcs WHERE region_id IS NOT NULL").map((p) => squaresOf(p, STRONGHOLD_SPAN));
    const at = placeSights(Number(this.meta("terrain_seed")), this.geography(), [...forts, ...this.sites().map(siteFootprint), ...this.villages().map(villageFootprint)]);
    this.setMeta("sights", JSON.stringify(at));
    this.sightsCache = at;
  }

  /**
   * The squares of everything on the map: camps, tents, targets and fortresses, headquarters and alliances' buildings, sites, villages and sights.
   * `but` leaves some of it out: one player's camp, one computer-run camp, one alliance's places, all targets, all sights.
   */
  private standing(but: { readonly account?: string; readonly neighbour?: string; readonly alliance?: string; readonly npcs?: boolean; readonly sights?: boolean } = {}): Footprint[] {
    const camps = this.neighbours === null ? [] : this.rows<MapPoint>("SELECT x, y FROM neighbours WHERE id != ?", but.neighbour ?? "");
    return [
      ...this.rows<MapPoint>("SELECT x, y FROM map_bases WHERE account_id != ?", but.account ?? "").map(campFootprint),
      ...camps.map(campFootprint),
      ...this.rows<MapPoint>("SELECT x, y FROM outposts").map(tentsFootprint),
      ...(but.npcs === true ? [] : this.rows<{ x: number; y: number; level: number }>("SELECT x, y, level FROM npcs").map(npcFootprint)),
      ...this.rows<MapPoint>("SELECT x, y FROM alliance_hqs WHERE alliance_id != ?", but.alliance ?? "").map(hqFootprint),
      ...this.rows<AllyBuilding>("SELECT building, x, y, level FROM ally_buildings WHERE alliance_id != ?", but.alliance ?? "").map((b) => buildingFootprint(b.building, b)),
      ...this.sites().map(siteFootprint),
      ...this.villages().map(villageFootprint),
      ...(but.sights === true ? [] : this.sights().map(sightFootprint)),
    ];
  }

  /** A random tile for something `span` squares across, well apart from everything in `taken`; closer on a crowded map. */
  private freeTile(taken: readonly Footprint[], span: number, land: BackgroundId | null = null): MapPoint {
    for (const gap of [SCATTER_SPACING, PLACEMENT_SPACING]) {
      const free = this.roomFor(span, taken, gap);
      for (let i = 0; i < 500; i++) {
        const p = { x: Math.floor(this.deps.random() * MAP_SIZE), y: Math.floor(this.deps.random() * MAP_SIZE) };
        if (land !== null && this.landOf(p) !== land) continue;
        if (free(p)) return p;
      }
    }
    // Take any ground nobody stands on.
    const free = this.roomFor(span, taken, 0);
    for (let x = 0; x < MAP_SIZE; x++) for (let y = 0; y < MAP_SIZE; y++) if (free({ x, y })) return { x, y };
    throw new Error("map full");
  }

  private randomU32(): number {
    return Math.floor(this.deps.random() * 0x1_0000_0000) >>> 0;
  }

  private rows<T>(query: string, ...bindings: (string | number | null)[]): T[] {
    return this.deps.sql.exec<T>(query, ...bindings);
  }

  private meta(key: string): string | number | null {
    return this.rows<{ value: string | number | null }>("SELECT value FROM meta WHERE key = ?", key)[0]?.value ?? null;
  }

  private setMeta(key: string, value: string | number): void {
    this.deps.sql.exec("INSERT INTO meta (key, value) VALUES (?, ?) ON CONFLICT (key) DO UPDATE SET value = excluded.value", key, value);
  }
}
