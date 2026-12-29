import type { BaseState } from "./base-state.ts";
import type { BackgroundId } from "./background.ts";
import { MAX_HERO_LEVEL } from "./data/hero-progression.ts";
import { HERO_IDS, heroesFor } from "./hero-id.ts";

/**
 * Banks `shards` on the first hero of the background's roster the player owns who can still rise (the first owned one when all are at the top). Shards only exist for owned
 * heroes, so a player with none yet gets nothing (the recruit draw is the way to a first hero).
 */
export const addShardsToOwned = (state: BaseState, background: BackgroundId | null, shards: number): BaseState => {
  if (shards <= 0) return state;
  // Without a background (a march coming home does not know it), every roster is looked through: a base only owns heroes of its own.
  const owned = (background === null ? HERO_IDS : heroesFor(background)).filter((h) => state.heroes.owned[h] !== undefined);
  const id = owned.find((h) => (state.heroes.owned[h]?.level ?? 0) < MAX_HERO_LEVEL) ?? owned[0];
  const entry = id === undefined ? undefined : state.heroes.owned[id];
  if (id === undefined || entry === undefined) return state;
  return { ...state, heroes: { ...state.heroes, owned: { ...state.heroes.owned, [id]: { ...entry, shards: entry.shards + shards } } } };
};
