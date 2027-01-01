import type { SeasonPhase } from "./season.ts";
import type { GearId } from "./gear.ts";
import type { BackgroundId } from "./background.ts";
/**
 * Shapes the server sends and the client reads for the world map (M3). Types only.
 * The server owns every number in them.
 */
import type { MapPoint, MarchResult } from "./base-state.ts";
import type { NpcKind } from "./data/npcs.ts";
import type { AllianceRank } from "./alliance.ts";
import type { HeroId } from "./hero-id.ts";
import type { HeroLoadout } from "./hero-loadout.ts";
import type { HelpKind } from "./help.ts";
import type { AlliancePerks } from "./alliance-perks.ts";
import type { ChestKind } from "./data/alliance-aid.ts";
import type { CosmeticId, CosmeticSlot } from "./data/cosmetics.ts";
import type { EventId } from "./data/events.ts";
import type { DailyMissionId, MissionMetric, QuestGoal, QuestId, WeeklyGoalId } from "./data/missions.ts";
import type { FortPartId } from "./data/fort.ts";
import type { Posture, Tactic } from "./data/tactics.ts";
import type { SweepChoice } from "./sweep-state.ts";
import type { Reward } from "./reward.ts";
import type { ProductKind, ProductSku } from "./data/store.ts";
import type { LeaderboardId } from "./leaderboard.ts";
import type { Liberation } from "./liberation.ts";
import type { Resources } from "./resources.ts";
import type { SiteKind, SiteLevel } from "./data/sites.ts";
import type { Troops } from "./troops.ts";
import type { Forecast } from "./scout.ts";
import type { NeedKind, VillageKind } from "./data/villages.ts";

export interface MapBaseView extends MapPoint {
  /** The player's public handle; account ids are never sent to other players. */
  readonly tag: string;
  readonly mine: boolean;
  /** Tag of the player's alliance, or null. */
  readonly alliance: string | null;
  /** How far the camp has come, 1 to 4 (campLook): its picture on the map. Missing until the server has seen the player's base. */
  readonly look?: number;
  /** The land the player comes from, only when the camp stands in another land: it keeps the look of home. */
  readonly home?: BackgroundId;
}

/** The tents of a player's expedition (src/expedition.ts). */
export interface MapOutpostView extends MapPoint {
  readonly tag: string;
  readonly mine: boolean;
  readonly alliance: string | null;
  readonly home: BackgroundId;
}

export interface MapHqView extends MapPoint {
  /** The alliance's tag (ASCII, the only alliance text drawn on the map canvas). */
  readonly tag: string;
  readonly mine: boolean;
  /** The alliance's level: its headquarters is drawn as large as it has come. Absent from older servers. */
  readonly level?: number;
}

/** A rally gathering or marching. Only the viewer's own alliance sees its rallies; the seed is never sent. */
export interface RallyView {
  readonly id: string;
  /** Handle of the player who started it. */
  readonly leader: string;
  readonly target: { readonly npcId: string; readonly kind: NpcKind; readonly level: number } & MapPoint;
  /** Epoch ms: joining closes here and the march leaves. */
  readonly gatherUntil: number;
  readonly arriveAt: number;
  readonly returnAt: number;
  readonly participants: number;
  readonly maxParticipants: number;
  /** Whether the viewer has joined. */
  readonly joined: boolean;
  /** Friendly neighbours who march along (src/neighbours.ts): their camps, and the fighters they bring. Absent when none do. */
  readonly friends?: { readonly camps: number; readonly fighters: number };
}

export interface MapNpcView extends MapPoint {
  readonly id: string;
  readonly kind: NpcKind;
  readonly level: number;
  /** The region this stronghold liberates when cleared; null for ordinary targets. */
  readonly region: number | null;
  /** Raiders at a neighbour's gate: the camp that calls for help, and until when it holds out (epoch ms). Absent for every other target. */
  readonly camp?: string;
  readonly until?: number;
}

/** A region held by the movement (GDD §4.5), with the alliance credited for it. */
export interface LiberationView extends Liberation {
  /** Tag of the credited alliance; null if it is no longer known. */
  readonly alliance: string | null;
  /** Where its fortress stands, so the map can show the place freed. Absent from older servers, and once it is lost. */
  readonly at?: MapPoint;
  /** The computer-run alliance that took it, by its number; absent when players did. */
  readonly ally?: number;
  /** When the army takes it back unless the movement keeps fighting there. Null once it is lost; absent from older servers. */
  readonly heldUntil?: number | null;
}

export const MARCH_PHASES = ["outbound", "returning"] as const;
export type MarchPhase = (typeof MARCH_PHASES)[number];

/** A resource site (docs/resource-sites-plan.md). `occupied` if any march holds it; `mine` if the viewer's. */
export interface MapSiteView extends MapPoint {
  /** `${kind}:${index}`, stable for a map's seed. */
  readonly id: string;
  readonly kind: SiteKind;
  readonly level: SiteLevel;
  readonly occupied: boolean;
  readonly mine: boolean;
  /** The contested zone the site is in (its sites are richer, and other alliances may fight for it), or null. Optional for older servers. */
  readonly zone?: number | null;
}

/** A contested zone (GDD §5): the tiles within `radius` of (x, y). */
export interface MapZoneView extends MapPoint {
  readonly id: number;
  readonly radius: number;
}

export interface MapMarchView {
  readonly id: string;
  readonly mine: boolean;
  readonly from: MapPoint;
  readonly to: MapPoint;
  readonly departAt: number;
  readonly arriveAt: number;
  readonly returnAt: number;
  /** A harvest march: the site it holds. Absent for battle marches. */
  readonly siteId?: string;
  /** When it leaves its goal for home, where that is not the moment it arrives. Epoch ms. */
  readonly leaveSiteAt?: number;
  /** It was called home on its way out. */
  readonly turned?: true;
  /** It brings a village what it needs (which need): nobody fights there, and it leaves at `leaveSiteAt`. Absent from older servers. */
  readonly aid?: NeedKind;
}

/**
 * The map's landmarks as the rules place them (`geographyOf`): sent once with the first map so a client need not run the road search
 * itself. Each path is flat tile coordinates [x0, y0, x1, y1, ...]; `oases` and `lagoon` likewise.
 */
export interface MapGeographyWire {
  readonly wadis: readonly (readonly number[])[];
  readonly roads: readonly (readonly number[])[];
  readonly oases: readonly number[];
  /** The lagoon's tiles. Older servers sent none. */
  readonly lagoon?: readonly number[];
  /** The sights inland, which hold their ground for everyone (src/sights.ts). Older servers sent none, and the client placed them itself. */
  readonly sights?: readonly { readonly id: string; readonly x: number; readonly y: number }[];
}

/** A camp the game runs (src/neighbours.ts). */
export interface NeighbourView extends MapPoint {
  readonly id: string;
  /** The number of its name (`neighbour.camp.<n>`). */
  readonly name: number;
  /** Its alliance (`neighbour.ally.<n>`). */
  readonly ally: number;
  readonly level: number;
  /** Its picture, 1 to 4, as a player's camp. */
  readonly look: number;
  readonly fighters: number;
  /** Until when it smokes after raiders got in; absent when it does not. */
  readonly hurtUntil?: number;
}

/** A neighbour's column on the map. */
export interface NeighbourMarchView {
  readonly id: string;
  readonly ally: number;
  readonly from: MapPoint;
  readonly to: MapPoint;
  readonly troops: number;
  readonly departAt: number;
  readonly arriveAt: number;
  readonly returnAt: number;
}

export interface NeighboursView {
  readonly camps: readonly NeighbourView[];
  readonly marches: readonly NeighbourMarchView[];
}

/** A village on the map and what it needs today. The player's trust with it is in their base (`state.villages`). */
export interface MapVillageView {
  readonly id: string;
  readonly kind: VillageKind;
  readonly x: number;
  readonly y: number;
  readonly need: NeedKind;
  /** The village day the need is for; an aid march sent now answers this day. */
  readonly day: number;
}

/** An alliance's building on the map. */
export interface MapAllyBuildingView extends MapPoint {
  readonly building: string;
  /** 0 while it is first built. */
  readonly level: number;
  readonly tag: string;
  readonly mine: boolean;
}

export interface MapSnapshot {
  readonly map: string;
  /** Seed for `terrainAt`. */
  readonly terrainSeed: number;
  readonly size: number;
  readonly bases: readonly MapBaseView[];
  readonly npcs: readonly MapNpcView[];
  readonly marches: readonly MapMarchView[];
  /** Resource sites on the map. Optional so clients built before sites still read the snapshot. */
  readonly sites?: readonly MapSiteView[];
  /** Villages with today's need (docs/villages-plan.md). Optional so clients built before villages still read the snapshot. */
  readonly villages?: readonly MapVillageView[];
  /** The computer-run camps and their columns. Optional so older clients still read the snapshot. */
  readonly neighbours?: NeighboursView;
  /** Contested zones. Optional so clients built before zones still read the snapshot. */
  readonly zones?: readonly MapZoneView[];
  /** Only on `GET /v1/map` (never on the socket): the landmarks, so the client skips computing them. */
  readonly geography?: MapGeographyWire;
  readonly hqs: readonly MapHqView[];
  /** Expedition camps (src/expedition.ts). Absent when there are none, and from older servers. */
  readonly outposts?: readonly MapOutpostView[];
  /** The buildings of every alliance on the map: they stand on their squares for everyone. Absent when there are none, and from older servers. */
  readonly allied?: readonly MapAllyBuildingView[];
  readonly rallies: readonly RallyView[];
  /** Regions held now or earlier this season; the server-wide production bonus follows from these. */
  readonly liberations: readonly LiberationView[];
  /** Server time, epoch ms. */
  readonly now: number;
}

/** A battle report, delivered when a march arrives. */
export interface BattleReport {
  readonly id: string;
  /** Epoch ms of the battle. */
  readonly at: number;
  readonly target: { readonly kind: NpcKind | null; readonly level: number } & MapPoint;
  readonly result: MarchResult;
  readonly sent: Troops;
  readonly survivors: Troops;
  readonly wounded: Troops;
  readonly lost: Troops;
  readonly defenders: Troops;
  readonly defendersKilled: Troops;
  readonly rounds: number;
  readonly loot: Resources;
  /** The battle seed, revealed once the battle is over, so anyone can replay it. */
  readonly seed: number | null;
  /** The heroes that took part, lead first. Present only when the march had heroes. */
  readonly heroes?: readonly HeroId[];
  /**
   * Set on an Ash Legion raid on the player's own base. Then `result` is the defender's (victory: raid beaten off), `sent` the troops
   * that were home, `defenders` the Legion force, `loot` the supplies taken from the beaten raid, and `stolen` what the Legion took.
   */
  readonly raid?: { readonly stolen: Resources };
  /**
   * Set on an army sweep of the player's camp (src/sweep.ts), told from the defender's side like a raid. `result` is `target_gone`
   * when the camp hid and nobody fought; `stolen` is what was lost with the camp's place, or left behind when hiding.
   */
  readonly sweep?: { readonly choice: SweepChoice; readonly stolen: Resources };
  /** How the march fought and how the target stood. Absent on rallies, raids and older reports. */
  readonly tactic?: Tactic;
  readonly posture?: Posture;
  /** The player's first victory at this level of the ladder: its `firstWin` reward comes home with the march. */
  readonly firstWin?: true;
  /** A piece of equipment found there; it comes home with the march (src/gear.ts). */
  readonly gear?: GearId;
}

/** Server → client messages on the map WebSocket. */
export type MapServerMessage =
  | { readonly type: "map"; readonly snapshot: MapSnapshot }
  /** Only what the neighbours did: their camps and columns, the targets that are gone and the new ones. Far smaller than the whole map. */
  | { readonly type: "neighbours"; readonly neighbours: NeighboursView; readonly gone: readonly string[]; readonly npcs: readonly MapNpcView[]; readonly now: number }
  | { readonly type: "report"; readonly report: BattleReport }
  /** The player's base changed on the server (e.g. a battle outcome); fetch `/v1/state` again. */
  | { readonly type: "base_changed"; readonly now: number };

// --- Alliances (M4) ---------------------------------------------------------------------------------------
// No wire type here ever carries an account id: players are named by handle, requests and rallies by opaque ids.

export interface AllianceMemberView {
  readonly handle: string;
  readonly rank: AllianceRank;
  /** Epoch ms. */
  readonly joinedAt: number;
  readonly me: boolean;
}

export interface AllianceView {
  readonly id: string;
  readonly name: string;
  readonly tag: string;
  readonly myRank: AllianceRank;
  readonly members: readonly AllianceMemberView[];
  readonly maxMembers: number;
  /** Where the alliance HQ stands on the map, or null until the leader places it. */
  readonly hq: MapPoint | null;
  /** Alliance buildings (their build status, donations and workers). Optional so older clients still read the view. */
  readonly buildings?: readonly AllianceBuildingView[];
  /** Every tile of the alliance's territory (HQ, finished linked buildings). Empty without an HQ. */
  readonly territory?: readonly MapPoint[];
  /** The alliance level, the donation points behind it, and the building slots the level allows. Optional for older clients. */
  readonly level?: number;
  readonly donationPoints?: number;
  readonly buildingSlots?: number;
  /** How many lantern posts it may have. They take no building slot. */
  readonly lanternSlots?: number;
  /** The army on its way to one of its posts, once seen, and the victories won near it so far. Null when it stays away. */
  readonly raid?: LanternRaidView | null;
  /** The lesson its leader marked for everyone, or null. */
  readonly firstLesson?: string | null;
  readonly lessons?: AllianceLessonsView;
  readonly companions?: readonly CompanionView[];
  readonly chests?: readonly AllianceChestView[];
  readonly today?: AllianceDayView;
  /** What the alliance gives each member now. */
  readonly perks?: AlliancePerks;
}

export interface LanternRaidView extends MapPoint {
  readonly post: string;
  readonly at: number;
  readonly wins: number;
  readonly winsNeeded: number;
}

/** One alliance building as its members see it. */
export interface AllianceBuildingView extends MapPoint {
  readonly building: string;
  readonly status: "building" | "done";
  /** Donated so far, per resource, and the donation the build needs. */
  readonly donated: Readonly<Record<string, number>>;
  readonly donationNeed: Readonly<Record<string, number>>;
  /** The soldiers at the site, how many build it in `buildMs`, and how many are on their way. */
  readonly workers: number;
  readonly workersNeed: number;
  readonly workersOnWay: number;
  /** The most that find work there, and the work in soldier-milliseconds: all of it, and what was done by `workAt` (src/alliance-work.ts). */
  readonly workersMax?: number;
  readonly work?: number;
  readonly workDone?: number;
  readonly workAt?: number | null;
  /** False while the building is cut off from the HQ (its territory does not count). */
  readonly active: boolean;
  /** The level it works at now (0 while first built). */
  readonly level?: number;
  /** When the soldiers at the site will be done (null while nobody is there), and how long the number it asks for takes. */
  readonly finishAt?: number | null;
  readonly buildMs?: number;
  readonly marches?: readonly WorkerMarchView[];
}

/** Workers on their way to a build, or at work on it since `arriveAt`. */
export interface WorkerMarchView {
  readonly id: string;
  readonly mine: boolean;
  readonly count: number;
  readonly from: MapPoint;
  readonly departAt: number;
  readonly arriveAt: number;
}

/** One alliance lesson as its members see it: the points given so far. The level and what is missing follow from them (rules). */
export type AllianceLessonsView = Readonly<Record<string, number>>;

/** A computer-run camp that keeps a small alliance company: the number of its name, and where it stands. */
export interface CompanionView extends MapPoint {
  readonly name: number;
  readonly level: number;
}

/** A chest a member's win left for everyone, that the viewer has not opened yet. */
export interface AllianceChestView {
  readonly id: string;
  readonly kind: ChestKind;
  readonly level: number;
  /** Who won it. */
  readonly handle: string;
  readonly at: number;
  /** What is in it. */
  readonly reward: Reward;
}

/** What the viewer has done for the alliance since the day began. */
export interface AllianceDayView {
  /** The day these counts are of (missionDay). */
  readonly day: number;
  readonly gives: number;
  readonly sent: number;
  readonly chests: number;
}

export interface AllianceListItem {
  readonly id: string;
  readonly name: string;
  readonly tag: string;
  readonly members: number;
  readonly maxMembers: number;
}

/** A member's call for help on a running upgrade or training. */
export interface HelpRequestView {
  readonly id: string;
  readonly handle: string;
  readonly kind: HelpKind;
  /** Epoch ms the job ends, shortened by every help. */
  readonly endsAt: number;
  readonly helps: number;
  readonly maxHelps: number;
  readonly mine: boolean;
  /** Whether the viewer already helped this request. */
  readonly helped: boolean;
}

export interface ChatMessage {
  /** Increases by one per message within an alliance's room. */
  readonly id: number;
  /** Epoch ms, server time. */
  readonly at: number;
  readonly handle: string;
  readonly rank: AllianceRank;
  /** Plain text. Render with `textContent` and `dir="auto"`, never as HTML. */
  readonly text: string;
}

/** Server → client messages on the alliance WebSocket. */
export type AllianceServerMessage =
  | { readonly type: "history"; readonly messages: readonly ChatMessage[] }
  | { readonly type: "chat"; readonly message: ChatMessage }
  /** Membership, ranks or HQ changed: fetch `GET /v1/alliance` again. */
  | { readonly type: "members_changed" }
  /** A help request was made or answered: fetch `GET /v1/alliance` again, and `/v1/state` if it was yours. */
  | { readonly type: "help_changed" }
  /** Alliance buildings, donations or workers changed: fetch `GET /v1/alliance` again. */
  | { readonly type: "buildings_changed" }
  /** The player is no longer in this alliance; the server closes the socket after this. */
  | { readonly type: "kicked" }
  | { readonly type: "error"; readonly reason: "rate_limited" | "bad_text" | "muted" };

/** Client → server messages on the alliance WebSocket. */
export type AllianceClientMessage = { readonly type: "chat"; readonly text: string };

// --- Live features (M7) -----------------------------------------------------------------------------------
// Players are named by handle only. Scores, XP and rank are the server's numbers.

export interface EventView {
  /** `id:index`, the name to send back when claiming. */
  readonly key: string;
  readonly id: EventId;
  readonly startsAt: number;
  readonly endsAt: number;
  readonly active: boolean;
  /** The viewer's score and rank in this window (rank is null before the first point). */
  readonly score: number;
  readonly rank: number | null;
  /** Index of the highest reward tier reached, or -1. */
  readonly tier: number;
  readonly tiers: readonly { readonly score: number }[];
  readonly claimed: boolean;
  readonly claimable: boolean;
  /** The event's text is a draft that needs historian review. */
  readonly needsReview: boolean;
}

export interface EventsResponse {
  readonly events: readonly EventView[];
  readonly now: number;
}

export interface LeaderboardEntryView {
  readonly rank: number;
  /** A player's handle, or an alliance's name on the alliance board. */
  readonly name: string;
  readonly score: number;
  readonly mine: boolean;
  /** Hall of Heroes badge from an earlier server: 1 gold, 2 silver, 3 bronze, 0 none (players only). */
  readonly badge: number;
  /** What the row's card shows. */
  readonly card: PlayerCardView | AllianceCardView;
}

export interface PlayerCardView {
  readonly kind: "player";
  readonly power: number;
  readonly regions: number;
  /** The player's alliance name, or "" without one. */
  readonly alliance: string;
}

export interface AllianceCardView {
  readonly kind: "alliance";
  readonly power: number;
  readonly territory: number;
  readonly zones: number;
  readonly buildings: number;
  readonly members: number;
  /** Where the alliance's HQ stands on the map, for "View on map"; null before it has one. */
  readonly hq: { readonly x: number; readonly y: number } | null;
}

/** One frozen winner of the colonial era (Hall of Heroes). */
export interface HallEntryView {
  readonly rank: number;
  readonly name: string;
  readonly score: number;
  readonly mine: boolean;
}

export interface HallResponse {
  /** False until the server has left the colonial era; the lists are then empty. */
  readonly open: boolean;
  readonly frozenAt: number | null;
  readonly boards: Readonly<Record<string, readonly HallEntryView[]>>;
  /** The viewer's badges from earlier servers, best first: 1, 2 or 3. */
  readonly myBadges: readonly number[];
  readonly now: number;
}

export interface LeaderboardResponse {
  readonly board: LeaderboardId;
  /** For the event board: the window it ranks. */
  readonly event: string | null;
  readonly entries: readonly LeaderboardEntryView[];
  /** The viewer's own place (their alliance's, on the alliance board); rank is null when unranked. */
  readonly me: { readonly rank: number | null; readonly score: number };
  readonly now: number;
}

export interface PassView {
  readonly season: number;
  readonly startsAt: number;
  readonly endsAt: number;
  readonly xp: number;
  readonly tier: number;
  readonly premium: boolean;
  readonly claimedFree: number;
  readonly claimedPremium: number;
  readonly now: number;
}

export interface WalletView {
  readonly speedupTokens: number;
  readonly usedTodayMs: number;
  readonly dailyCapMs: number;
}

export interface ProductView {
  readonly sku: ProductSku;
  readonly kind: ProductKind;
  readonly priceHintUsdCents: number;
  /** Already owned (premium pass this season, a cosmetic), so it cannot be bought again. */
  readonly owned: boolean;
  readonly dailyLimit: number | null;
}

export interface StoreView {
  readonly products: readonly ProductView[];
  readonly wallet: WalletView;
  readonly cosmetics: { readonly owned: readonly CosmeticId[]; readonly equipped: Readonly<Partial<Record<CosmeticSlot, CosmeticId>>> };
  /** Whether this server can check receipts at all (false: the store is browse-only). */
  readonly canRedeem: boolean;
  readonly now: number;
}

export interface DailyMissionView {
  readonly id: DailyMissionId;
  readonly metric: MissionMetric;
  readonly target: number;
  readonly progress: number;
  readonly done: boolean;
  readonly claimed: boolean;
  readonly reward: Reward;
  readonly passXp: number;
}

export interface WeeklyGoalView {
  readonly id: WeeklyGoalId;
  readonly metric: MissionMetric;
  readonly target: number;
  readonly progress: number;
  readonly done: boolean;
  readonly claimed: boolean;
  readonly reward: Reward;
  readonly passXp: number;
}

/** The alliance's great fort of the week (src/fort.ts), as one member sees it. */
export interface FortView {
  readonly week: number;
  readonly endsAt: number;
  /** Damage by the whole alliance, and by the viewer. */
  readonly damage: number;
  readonly mine: number;
  readonly parts: readonly { readonly id: FortPartId; readonly at: number; readonly fallen: boolean; readonly claimed: boolean; readonly reward: Reward }[];
  /** The members who hit it hardest, best first. */
  readonly top: readonly { readonly name: string; readonly damage: number; readonly mine: boolean }[];
  readonly now: number;
}

export interface QuestView {
  readonly id: QuestId;
  /** What the quest asks, so the client can name the building in its text. */
  readonly goal: QuestGoal;
  readonly progress: number;
  readonly target: number;
  readonly done: boolean;
  readonly reward: Reward;
  /** 1-based place of this quest in the chain, and the chain's length. */
  readonly step: number;
  readonly steps: number;
}

/** GET /v1/missions: today's daily missions and the current beginner quest (null once the chain is finished). */
export interface MissionsView {
  readonly day: number;
  /** This week's three goals, and when they reset. Optional so older clients still read the view. */
  readonly weekly?: readonly WeeklyGoalView[];
  readonly weekResetsAt?: number;
  /** Epoch ms of the next daily reset. */
  readonly resetsAt: number;
  readonly daily: readonly DailyMissionView[];
  readonly quest: QuestView | null;
  readonly now: number;
}

/** POST /v1/scout/best: the march the lookouts advise (src/best-march.ts), with the watchtower's forecast for it (null: nobody is home). */
export interface BestMarchView {
  readonly tactic: Tactic;
  readonly heroes: HeroLoadout | null;
  readonly troops: Troops;
  readonly needed: number;
  readonly forecast: Forecast | null;
  readonly watchtower: number;
  readonly now: number;
}

/** POST /v1/scout: the watchtower's forecast for a march (null: no NPC of that level, or nobody sent), and the tower's level. */
export interface ScoutView {
  readonly forecast: Forecast | null;
  readonly watchtower: number;
  readonly now: number;
}

// --- Seasons and the contest of the alliances ----------------------------------------------------------------------

export interface SeasonNameView {
  readonly board: "players" | "alliances";
  readonly rank: number;
  readonly name: string;
  readonly tag: string | null;
  readonly score: number;
}

export interface SeasonFallView {
  readonly at: number;
  readonly name: string;
  readonly alliance: string | null;
}

/** GET /v1/season. Before the first season only the first five fields are there. */
export interface SeasonView {
  readonly phase: SeasonPhase;
  readonly index: number;
  readonly startsAt: number;
  readonly now: number;
  readonly past: readonly { readonly season: number; readonly fall?: SeasonFallView; readonly names: readonly SeasonNameView[] }[];
  readonly capitalAt?: number;
  readonly closesAt?: number;
  readonly endsAt?: number;
  /** Regions held in all the lands, and the players who fought before the capital opened: both make its walls. */
  readonly held?: number;
  readonly players?: number;
  readonly walls?: number;
  readonly damage?: number;
  /** The player's own harm to the walls, and their points. */
  readonly mine?: number;
  readonly points?: number;
  readonly step?: number;
  readonly steps?: readonly { readonly points: number; readonly reward: Reward }[];
  readonly fallReward?: Reward;
  /** How the garrison stands today, and when the camp may attack again. */
  readonly posture?: Posture;
  readonly readyAt?: number;
  readonly fall?: SeasonFallView;
  readonly leaders?: readonly SeasonNameView[];
  readonly claim?: { readonly season: number; readonly reward: Reward } | null;
}

export interface ContestView {
  readonly week: number;
  readonly endsAt: number;
  /** The points an alliance needs for a prize. */
  readonly least: number;
  readonly rows: readonly { readonly rank: number; readonly name: string; readonly tag: string; readonly points: number; readonly mine: boolean }[];
  readonly prizes: readonly Reward[];
  readonly last: { readonly rank: number; readonly points: number; readonly prize: Reward; readonly waits: boolean } | null;
  readonly now: number;
}
