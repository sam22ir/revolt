import type { Worn } from "./gear.ts";
import type { BackgroundId } from "./background.ts";
import type { BuildingId } from "./building-id.ts";
import type { HeroId } from "./hero-id.ts";
import { EMPTY_HERO_ROSTER, type HeroRoster } from "./hero-roster.ts";
import { DEVELOPED_LEVELS, DEVELOPED_RESOURCES, DEVELOPED_TROOPS, NEW_BASE_LEVELS, NEW_BASE_RESOURCES, NEW_BASE_TROOPS } from "./data/start.ts";
import type { EraJump } from "./era-jump.ts";
import type { Resources } from "./resources.ts";
import type { TroopId } from "./troop-id.ts";
import { ZERO_TROOPS, type Troops } from "./troops.ts";
import type { Tactic } from "./data/tactics.ts";
import type { SweepLedger } from "./sweep-state.ts";
import type { TaleAnswer } from "./tale-state.ts";
import type { LessonId, NeedKind } from "./data/villages.ts";
import type { VillageTrust } from "./villages.ts";
import type { GiftLedger } from "./gifts.ts";
import type { ItemCounts } from "./items.ts";
import type { SparkLedger } from "./alliance-shop.ts";
import type { Guard } from "./alliance-aid.ts";
import type { AlliancePerks } from "./alliance-perks.ts";

export interface UpgradeJob {
  readonly building: BuildingId;
  readonly toLevel: number;
  /** Epoch ms. */
  readonly startedAt: number;
  /** Epoch ms. */
  readonly endsAt: number;
}

/** One barracks batch: `count` units of one type, all ready at `endsAt`. */
export interface TrainingJob {
  readonly troop: TroopId;
  readonly count: number;
  /** Epoch ms. */
  readonly startedAt: number;
  /** Epoch ms. */
  readonly endsAt: number;
}

/** One academy study: `lesson` is learned for good at `endsAt`. */
export interface StudyJob {
  readonly lesson: LessonId;
  /** Epoch ms. */
  readonly startedAt: number;
  /** Epoch ms. */
  readonly endsAt: number;
}

/** One infirmary batch: these wounded troops are being nursed and come home ready at `endsAt`. */
export interface HealingJob {
  readonly troops: Troops;
  /** Epoch ms. */
  readonly startedAt: number;
  /** Epoch ms. */
  readonly endsAt: number;
}

export interface MapPoint {
  readonly x: number;
  readonly y: number;
}

export const MARCH_RESULTS = ["victory", "defeat", "target_gone"] as const;
export type MarchResult = (typeof MARCH_RESULTS)[number];

/** What came of a march at its target. `survivors + wounded + lost` equals the troops sent. */
export interface MarchOutcome {
  readonly result: MarchResult;
  readonly survivors: Troops;
  readonly wounded: Troops;
  readonly lost: Troops;
  readonly loot: Resources;
}

/** Story progress for the player's background: chapters claimed, and victories won with a hero. */
export interface StoryProgress {
  readonly chapter: number;
  readonly victories: number;
}

export const START_STORY: StoryProgress = { chapter: 0, victories: 0 };

/** The heroes a march took, frozen at departure: who, and the level each had then. */
export interface MarchHeroes {
  readonly lead: HeroId;
  readonly deputies: readonly HeroId[];
  readonly levels: Readonly<Partial<Record<HeroId, number>>>;
  /** What each wore as they left (src/gear.ts). Absent when nobody wore anything. */
  readonly gear?: Readonly<Partial<Record<HeroId, Worn>>>;
}

/** A march as the player's base sees it: troops away, timing, and the outcome once the battle happened. */
export interface MarchState {
  readonly id: string;
  readonly target: { readonly npcId: string; readonly level: number } & MapPoint;
  readonly from: MapPoint;
  readonly troops: Troops;
  /** Epoch ms. */
  readonly departAt: number;
  readonly arriveAt: number;
  readonly returnAt: number;
  /** The rally this march belongs to, if it joined one. Its timing is the rally's. */
  readonly rallyId?: string;
  /** A harvest march: the resource site it holds (`target.npcId` is then the site id too, `target.level` is 0). */
  readonly siteId?: string;
  /**
   * An aid march to a village (docs/villages-plan.md): the need it answers, on which village day, and what it carried (paid at
   * departure; brought back if the village was already helped that day). `target.npcId` is the village id, `target.level` 0.
   */
  readonly aid?: { readonly village: string; readonly need: NeedKind; readonly day: number; readonly cost: Resources };
  /** Fighters lent to a friend's camp (src/alliance-aid.ts): whose, and until when they stay. `target.npcId` is `camp:<name>`, `target.level` 0. */
  readonly guard?: { readonly handle: string; readonly until: number };
  /** Soldiers building for the alliance (src/alliance-crew.ts): on their way to it, at work, or on their way home once `outcome` is set. */
  readonly work?: { readonly building: string };
  /**
   * When it left its goal for home, where that is not the moment it arrived: a harvest called home or hurried, soldiers done with a building,
   * a march that turned round (src/march-orders.ts). Epoch ms.
   */
  readonly leaveSiteAt?: number;
  /** It was called home before it reached its goal. */
  readonly turned?: true;
  /** It left from the expedition camp (src/expedition.ts) and comes back to it. */
  readonly expedition?: true;
  /** An attack on the capital (src/season.ts): it has no place on the map. */
  readonly capital?: true;
  /** How the march fights (data/tactics.ts). Absent on rallies, harvests, aid and older marches. */
  readonly tactic?: Tactic;
  /** Heroes leading the march, if any. Their battle effects use the levels recorded here. */
  readonly heroes?: MarchHeroes;
  /** Set by the map server when the march arrives; the march comes home lazily at `returnAt`. */
  readonly outcome: MarchOutcome | null;
}

/** Ash Legion raid bookkeeping (src/raid.ts): the last window settled, and when the shield a lost raid left ends (epoch ms, 0 for none). */
export interface RaidLedger {
  readonly settledWindow: number;
  readonly shieldUntil: number;
}

/** The camp's one expedition (src/expedition.ts): where its tents stand, who is in them, and when they are pitched; `homeAt` once it is called back. */
export interface Expedition {
  readonly at: MapPoint;
  readonly troops: Troops;
  /** When they set out: for the tents, or for home once `homeAt` is set. */
  readonly sentAt: number;
  readonly arriveAt: number;
  readonly homeAt?: number;
  /** Where they set out from, and the march the map shows for the way. Absent on those sent before tents were marches. */
  readonly from?: MapPoint;
  readonly march?: string;
}

export interface BaseState {
  /** Raids settled so far. Absent until the first modern-era read. */
  readonly raid?: RaidLedger;
  /** Set once, when the server's jump to the modern era was applied to this base (`applyEraJump`); absent before. */
  readonly eraJump?: EraJump;
  /** Army sweeps (src/sweep.ts): what was settled, the player's order for the one coming, and how many the camp lived through. Absent until the HQ is big enough. */
  readonly sweep?: SweepLedger;
  /** The last camp story answered (src/tale.ts). Absent until the first. */
  readonly tale?: TaleAnswer;
  /** Levels of the ladder beaten at least once (src/ladder.ts), ascending. Absent until the first. */
  readonly beaten?: readonly number[];
  /** Speed-ups in the bag (src/items.ts). Absent until the first. */
  readonly items?: ItemCounts;
  /** Gifts taken and parcels waiting (src/gifts.ts). Absent until the first is taken or comes. */
  readonly gifts?: GiftLedger;
  /** How often the player came to the aid of each computer-run alliance (src/neighbours.ts), by its number. Absent until the first time. */
  readonly friends?: Readonly<Record<string, number>>;
  /** What the player's alliance gives them (src/alliance-perks.ts). Kept up to date by the server; absent without one. */
  readonly perks?: AlliancePerks;
  /** The camp stands on foreign ground outside its alliance's (src/lands.ts). Kept up to date by the server; absent at home. */
  readonly abroad?: true;
  /** When the camp last sent an attack on the capital (src/season.ts). Absent before the first. */
  readonly assaultAt?: number;
  /** Fighters camped far from here. Absent without any. */
  readonly expedition?: Expedition;
  /** Fighters friends lent to this camp (src/alliance-aid.ts). Absent until the first. */
  readonly guards?: readonly Guard[];
  /** Sparks earned by giving to an alliance, and what they bought today (src/alliance-shop.ts). Absent until the first. */
  readonly sparks?: SparkLedger;
  readonly resources: Resources;
  readonly levels: Readonly<Record<BuildingId, number>>;
  /** What the first builders are at. */
  readonly queue: UpgradeJob | null;
  /** What the second builders are at (src/builders.ts); absent or null when they are free, or have not come yet. */
  readonly queue2?: UpgradeJob | null;
  /** Troops at home, ready to march. */
  readonly troops: Troops;
  /** Troops wounded in battle, waiting for the infirmary. */
  readonly wounded: Troops;
  /** One barracks queue, separate from the build queue. */
  readonly training: TrainingJob | null;
  /** One infirmary batch, separate from both. */
  readonly healing: HealingJob | null;
  /** Recruited heroes, their levels and shards, and the pity counter. */
  readonly heroes: HeroRoster;
  /** Campaign progress (GDD §4.8). */
  readonly story: StoryProgress;
  /** Marches out on the map. */
  readonly marches: readonly MarchState[];
  /** The player's trust with each village they have helped, by village id. */
  readonly villages: Readonly<Record<string, VillageTrust>>;
  /** Lessons the villages have taught, in the order taught: they can be studied at the academy. */
  readonly lessonsTaught: readonly LessonId[];
  /** Lessons studied: their effects apply (effects.ts). */
  readonly lessons: readonly LessonId[];
  /** The academy's one study in progress. */
  readonly study: StudyJob | null;
  /** Epoch ms up to which production has been settled. Never moves backwards. */
  readonly lastUpdated: number;
}

/** A built base with the developed start (DEVELOPED_*): for tests and imported saves. New accounts use `createNewBaseState`. */
export const createBaseState = (now: number): BaseState => ({
  resources: DEVELOPED_RESOURCES,
  levels: DEVELOPED_LEVELS,
  queue: null,
  troops: DEVELOPED_TROOPS,
  wounded: ZERO_TROOPS,
  training: null,
  healing: null,
  heroes: EMPTY_HERO_ROSTER,
  story: START_STORY,
  marches: [],
  villages: {},
  lessonsTaught: [],
  lessons: [],
  study: null,
  lastUpdated: now,
});

/** A brand-new account's base (GDD §4.11): every building a plot at level 0, empty stores, no troops. */
export const createNewBaseState = (now: number): BaseState => ({
  ...createBaseState(now),
  resources: NEW_BASE_RESOURCES,
  levels: NEW_BASE_LEVELS,
  troops: NEW_BASE_TROOPS,
});
