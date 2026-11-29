import type { BackgroundId } from "../background.ts";
import type { BuildingId } from "../building-id.ts";
import type { EraId } from "../era-id.ts";
import type { HeroId } from "../hero-id.ts";
import type { Resources } from "../resources.ts";
import type { TroopId } from "../troop-id.ts";

/**
 * Story chapters per background (GDD §4.8). EVERY chapter here is placeholder, pending historian review (GDD §6):
 * `reviewed` stays false until a historian signs the text off (see docs/story-review.md). Chapter text lives in i18n
 * as `story.<background>.<chapterId>.title` and `.scene1` … `.scene<scenes>`, each starting with the draft marker.
 * Objectives use only existing mechanics. Algeria's draft text is set in the Aurès, autumn 1954 to winter 1954–55, and
 * names only events and institutions, never real people; its claims and sources for the reviewer are in
 * docs/story-review-algeria.md. Vietnam's is still neutral scene-setting.
 */

export type Objective =
  | { readonly kind: "building_level"; readonly building: BuildingId; readonly level: number }
  /** Troops owned, at home or out on a march. */
  | { readonly kind: "troops_owned"; readonly count: number }
  /** `hero: null` means any hero. */
  | { readonly kind: "hero_recruited"; readonly hero: HeroId | null }
  | { readonly kind: "hero_level"; readonly hero: HeroId | null; readonly level: number }
  /** Victories won with a hero leading the march. */
  | { readonly kind: "victories"; readonly count: number }
  /** Troops of one type owned, at home or out on a march. */
  | { readonly kind: "troop_owned"; readonly troop: TroopId; readonly count: number }
  /** Victories won with a hero leading the march since the server's jump to the modern era. */
  | { readonly kind: "era_victories"; readonly count: number }
  /** Villages helped at least once. */
  | { readonly kind: "villages_helped"; readonly count: number };

export interface ChapterReward {
  readonly resources: Resources;
  /** Shards for the first owned hero of the background roster; none if the player owns no hero yet. */
  readonly shards: number;
}

export interface StoryChapter {
  readonly id: string;
  /** Number of scenes; scene `n` is the i18n key `story.<background>.<id>.scene<n>`. */
  readonly scenes: number;
  readonly objectives: readonly Objective[];
  readonly reward: ChapterReward;
  /** The era the chapter belongs to; the first era when absent. A modern chapter stays hidden until the server has made the jump. */
  readonly era?: EraId;
  /** True only after a historian has reviewed the chapter's text. Always false in M5. */
  readonly reviewed: boolean;
}

const r = (food: number, materiel: number, funds: number, support: number, water = 0, fuel = 0): Resources => ({ food, materiel, funds, support, water, fuel });

// Placeholder balance for M5. Chapter 1 can be finished from the starting resources, and its reward pays for the first
// recruit draw (funds), so a new player needs no other source.
export const STORY: Readonly<Record<BackgroundId, readonly StoryChapter[]>> = {
  algeria: [
    {
      id: "ch1",
      scenes: 2,
      objectives: [{ kind: "building_level", building: "hq", level: 2 }],
      reward: { resources: r(100, 100, 300, 30), shards: 10 },
      reviewed: false,
    },
    {
      id: "ch2",
      scenes: 3,
      objectives: [
        { kind: "hero_recruited", hero: null },
        { kind: "troops_owned", count: 20 },
      ],
      reward: { resources: r(200, 200, 200, 20), shards: 20 },
      reviewed: false,
    },
    {
      id: "ch3",
      scenes: 3,
      objectives: [
        { kind: "victories", count: 1 },
        { kind: "hero_level", hero: null, level: 2 },
      ],
      reward: { resources: r(400, 400, 400, 40), shards: 10 },
      reviewed: false,
    },
    // The modern era (era plan): the region is free and the Iron Crown sends the Ash Legion. Fictional enemies only, no place or
    // real people named. Rewards pay in water and fuel, the modern producers, next to the usual stores.
    {
      id: "ch4",
      era: "modern",
      scenes: 3,
      objectives: [
        { kind: "building_level", building: "well", level: 4 },
        { kind: "building_level", building: "oil_depot", level: 4 },
      ],
      reward: { resources: r(200, 200, 300, 30, 300, 250), shards: 10 },
      reviewed: false,
    },
    {
      id: "ch5",
      era: "modern",
      scenes: 3,
      objectives: [
        { kind: "troop_owned", troop: "sniper", count: 15 },
        { kind: "troop_owned", troop: "tank", count: 5 },
      ],
      reward: { resources: r(500, 500, 400, 40, 200, 200), shards: 15 },
      reviewed: false,
    },
    {
      id: "ch6",
      era: "modern",
      scenes: 3,
      objectives: [
        { kind: "era_victories", count: 5 },
        { kind: "villages_helped", count: 3 },
      ],
      reward: { resources: r(700, 700, 700, 60, 400, 300), shards: 20 },
      reviewed: false,
    },
  ],
  // Placeholder for M6, pending historian review (GDD §6, docs/story-review.md). Same mechanics and balance as Algeria's
  // chapters; the first hero (a trail scout) is paid for by chapter 1, as the courier is there.
  vietnam: [
    {
      id: "ch1",
      scenes: 2,
      objectives: [{ kind: "building_level", building: "hq", level: 2 }],
      reward: { resources: r(100, 100, 300, 30), shards: 10 },
      reviewed: false,
    },
    {
      id: "ch2",
      scenes: 2,
      objectives: [
        { kind: "hero_recruited", hero: null },
        { kind: "troops_owned", count: 20 },
      ],
      reward: { resources: r(200, 200, 200, 20), shards: 20 },
      reviewed: false,
    },
    {
      id: "ch3",
      scenes: 2,
      objectives: [
        { kind: "victories", count: 1 },
        { kind: "hero_level", hero: null, level: 2 },
      ],
      reward: { resources: r(400, 400, 400, 40), shards: 10 },
      reviewed: false,
    },
  ],
};
