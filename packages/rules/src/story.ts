import type { World } from "./liberation.ts";
import { advance } from "./advance.ts";
import type { BaseState } from "./base-state.ts";
import { DEFAULT_BACKGROUND, type BackgroundId } from "./background.ts";
import { STORY, type Objective, type StoryChapter } from "./data/story.ts";
import { FIRST_ERA, type EraId } from "./era-id.ts";
import { HERO_IDS } from "./hero-id.ts";
import { addShardsToOwned } from "./hero-shards.ts";
import { storageCapFor } from "./production.ts";
import { mapResources } from "./resources.ts";
import { totalTroops, ZERO_TROOPS } from "./troops.ts";

export const STORY_BLOCK_REASONS = ["objectives_unmet", "story_complete"] as const;
export type StoryBlockReason = (typeof STORY_BLOCK_REASONS)[number];

export type StoryResult =
  | { readonly ok: true; readonly state: BaseState }
  | { readonly ok: false; readonly reason: StoryBlockReason; readonly state: BaseState };

export const chaptersFor = (background: BackgroundId = DEFAULT_BACKGROUND): readonly StoryChapter[] => STORY[background];

/** Whether a chapter can be read and claimed in `era`: a modern chapter waits for the jump. */
export const chapterInEra = (chapter: StoryChapter, era: EraId = FIRST_ERA): boolean => (chapter.era ?? FIRST_ERA) === FIRST_ERA || era === "modern";

/** The chapter the player is on, or null when the campaign is finished (or the next chapter belongs to a later era). */
export const currentChapter = (state: BaseState, background: BackgroundId = DEFAULT_BACKGROUND, era: EraId = FIRST_ERA): StoryChapter | null => {
  const chapter = chaptersFor(background)[state.story.chapter];
  return chapter !== undefined && chapterInEra(chapter, era) ? chapter : null;
};

export interface ObjectiveProgress {
  readonly done: boolean;
  readonly have: number;
  readonly need: number;
}

const ownedTroops = (state: BaseState): number => totalTroops(state.troops) + totalTroops(state.expedition?.troops ?? ZERO_TROOPS) + state.marches.reduce((n, m) => n + totalTroops(m.troops), 0);

const bestHeroLevel = (state: BaseState, hero: string | null): number =>
  HERO_IDS.reduce((best, id) => (hero === null || hero === id ? Math.max(best, (state.heroes.owned[id]?.level ?? 0)) : best), 0);

/** Progress on one objective, computed only from `state`. */
export const objectiveProgress = (state: BaseState, o: Objective): ObjectiveProgress => {
  let have: number;
  let need: number;
  switch (o.kind) {
    case "building_level":
      have = state.levels[o.building];
      need = o.level;
      break;
    case "troops_owned":
      have = ownedTroops(state);
      need = o.count;
      break;
    case "hero_recruited":
      have = bestHeroLevel(state, o.hero) > 0 ? 1 : 0;
      need = 1;
      break;
    case "hero_level":
      have = bestHeroLevel(state, o.hero);
      need = o.level;
      break;
    case "victories":
      have = state.story.victories;
      need = o.count;
      break;
    case "troop_owned":
      have = state.troops[o.troop] + (state.expedition?.troops[o.troop] ?? 0) + state.marches.reduce((n, m) => n + m.troops[o.troop], 0);
      need = o.count;
      break;
    case "era_victories":
      have = Math.max(0, state.story.victories - (state.eraJump?.victories ?? 0));
      need = o.count;
      break;
    case "villages_helped":
      have = Object.values(state.villages).filter((v) => v.helpedDay >= 0).length;
      need = o.count;
      break;
    case "heroes_owned":
      have = Object.keys(state.heroes.owned).length;
      need = o.count;
      break;
    case "lessons_studied":
      have = state.lessons.length;
      need = o.count;
      break;
    case "sweeps_survived":
      have = state.sweep?.survived ?? 0;
      need = o.count;
      break;
  }
  return { done: have >= need, have: Math.min(have, need), need };
};

export type ChapterStatus = "in_progress" | "ready" | "complete";

/** Where the current chapter stands: objectives under way, all met and waiting to be claimed, or the campaign is done. */
export const chapterStatus = (state: BaseState, background: BackgroundId = DEFAULT_BACKGROUND, era: EraId = FIRST_ERA): ChapterStatus => {
  const chapter = currentChapter(state, background, era);
  if (chapter === null) return "complete";
  return chapter.objectives.every((o) => objectiveProgress(state, o).done) ? "ready" : "in_progress";
};

/** Claims the current chapter's reward once its objectives are met and moves on to the next chapter. */
export const claimChapter = (state: BaseState, now: number, world: World, background: BackgroundId = DEFAULT_BACKGROUND, era: EraId = FIRST_ERA): StoryResult => {
  const s = advance(state, now, world);
  const chapter = currentChapter(s, background, era);
  if (chapter === null) return { ok: false, reason: "story_complete", state: s };
  if (!chapter.objectives.every((o) => objectiveProgress(s, o).done)) return { ok: false, reason: "objectives_unmet", state: s };
  const cap = storageCapFor(s);
  // Like loot: fills storage up to the cap, and never lowers an amount already above it.
  const resources = mapResources((id) => Math.max(s.resources[id], Math.min(cap[id], s.resources[id] + chapter.reward.resources[id])));
  let next: BaseState = { ...s, resources, story: { ...s.story, chapter: s.story.chapter + 1 } };
  next = addShardsToOwned(next, background, chapter.reward.shards);
  return { ok: true, state: next };
};
