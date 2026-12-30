import type { BackgroundId } from "../background.ts";
import type { BuildingId } from "../building-id.ts";
import type { EraId } from "../era-id.ts";
import type { HeroId } from "../hero-id.ts";
import type { Resources } from "../resources.ts";
import type { TroopId } from "../troop-id.ts";

/**
 * Story chapters per background (GDD §4.8). The countries, wars, places and people are invented (GDD §6):
 * `reviewed` stays false until a native reader and a sensitivity reader sign the text off (see docs/story-review.md). Chapter text lives in i18n
 * as `story.<background>.<chapterId>.title` and `.scene1` … `.scene<scenes>`; its picture is art/story/<background>/<chapterId>.webp.
 * Objectives use only existing mechanics. The first country's ten chapters go from the first autumn to the day of
 * freedom and name no real country, place, date, party or person. The far lands' ten follow the same steps with stories of their own.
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
  | { readonly kind: "villages_helped"; readonly count: number }
  | { readonly kind: "heroes_owned"; readonly count: number }
  /** Lessons learned from the villages at the academy. */
  | { readonly kind: "lessons_studied"; readonly count: number }
  /** Army sweeps the camp has come through, by fighting, hiding or moving (src/sweep.ts). */
  | { readonly kind: "sweeps_survived"; readonly count: number };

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
const FAR_CHAPTERS: readonly StoryChapter[] = [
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
  {
    id: "ch4",
    scenes: 3,
    objectives: [
      { kind: "villages_helped", count: 2 },
      { kind: "troops_owned", count: 60 },
    ],
    reward: { resources: r(700, 600, 600, 60), shards: 10 },
    reviewed: false,
  },
  {
    id: "ch5",
    scenes: 3,
    objectives: [
      { kind: "building_level", building: "hq", level: 4 },
      { kind: "heroes_owned", count: 2 },
    ],
    reward: { resources: r(900, 900, 900, 80), shards: 12 },
    reviewed: false,
  },
  {
    id: "ch6",
    scenes: 3,
    objectives: [
      { kind: "lessons_studied", count: 2 },
      { kind: "hero_level", hero: null, level: 3 },
    ],
    reward: { resources: r(1200, 1000, 1200, 90), shards: 14 },
    reviewed: false,
  },
  {
    id: "ch7",
    scenes: 3,
    objectives: [
      { kind: "victories", count: 10 },
      { kind: "troops_owned", count: 120 },
    ],
    reward: { resources: r(1500, 1700, 1300, 100), shards: 16 },
    reviewed: false,
  },
  {
    id: "ch8",
    scenes: 3,
    objectives: [
      { kind: "sweeps_survived", count: 3 },
      { kind: "building_level", building: "watchtower", level: 4 },
    ],
    reward: { resources: r(2000, 2000, 1800, 120), shards: 18 },
    reviewed: false,
  },
  {
    id: "ch9",
    scenes: 3,
    objectives: [
      { kind: "villages_helped", count: 5 },
      { kind: "victories", count: 25 },
    ],
    reward: { resources: r(2500, 2200, 2500, 200), shards: 20 },
    reviewed: false,
  },
  {
    id: "ch10",
    scenes: 3,
    objectives: [
      { kind: "building_level", building: "hq", level: 6 },
      { kind: "victories", count: 40 },
    ],
    reward: { resources: r(4000, 4000, 4000, 400), shards: 30 },
    reviewed: false,
  },
];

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
    {
      id: "ch4",
      scenes: 3,
      objectives: [
        { kind: "villages_helped", count: 2 },
        { kind: "troops_owned", count: 60 },
      ],
      reward: { resources: r(700, 600, 600, 60), shards: 10 },
      reviewed: false,
    },
    {
      id: "ch5",
      scenes: 3,
      objectives: [
        { kind: "building_level", building: "hq", level: 4 },
        { kind: "heroes_owned", count: 2 },
      ],
      reward: { resources: r(900, 900, 900, 80), shards: 12 },
      reviewed: false,
    },
    {
      id: "ch6",
      scenes: 3,
      objectives: [
        { kind: "lessons_studied", count: 2 },
        { kind: "hero_level", hero: null, level: 3 },
      ],
      reward: { resources: r(1200, 1000, 1200, 90), shards: 14 },
      reviewed: false,
    },
    {
      id: "ch7",
      scenes: 3,
      objectives: [
        { kind: "victories", count: 10 },
        { kind: "troops_owned", count: 120 },
      ],
      reward: { resources: r(1500, 1700, 1300, 100), shards: 16 },
      reviewed: false,
    },
    {
      id: "ch8",
      scenes: 3,
      objectives: [
        { kind: "sweeps_survived", count: 3 },
        { kind: "building_level", building: "watchtower", level: 4 },
      ],
      reward: { resources: r(2000, 2000, 1800, 120), shards: 18 },
      reviewed: false,
    },
    {
      id: "ch9",
      scenes: 3,
      objectives: [
        { kind: "villages_helped", count: 5 },
        { kind: "victories", count: 25 },
      ],
      reward: { resources: r(2500, 2200, 2500, 200), shards: 20 },
      reviewed: false,
    },
    {
      id: "ch10",
      scenes: 3,
      objectives: [
        { kind: "building_level", building: "hq", level: 6 },
        { kind: "victories", count: 40 },
      ],
      reward: { resources: r(4000, 4000, 4000, 400), shards: 30 },
      reviewed: false,
    },
    // The modern era (era plan): the region is free and the Iron Crown sends the Ash Legion. Fictional enemies only, no place or
    // real people named. Rewards pay in water and fuel, the modern producers, next to the usual stores.
    {
      id: "after1",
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
      id: "after2",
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
      id: "after3",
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
  // The far lands' ten chapters each (GDD §2.4): their own stories in words and pictures, the first country's steps and rewards.
  vietnam: FAR_CHAPTERS,
  island: FAR_CHAPTERS,
};
