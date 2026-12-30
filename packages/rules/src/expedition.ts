import type { World } from "./liberation.ts";
import { advance } from "./advance.ts";
import type { BackgroundId } from "./background.ts";
import type { BaseState, Expedition, MapPoint } from "./base-state.ts";
import { EXPEDITION_COST_PER_LEVEL, EXPEDITION_MIN_HQ, EXPEDITION_ROOM_PER_LEVEL, SAIL_MS } from "./data/lands.ts";
import { canAfford, mapResources, subtractResources, type Resources } from "./resources.ts";
import { COMBAT_TROOP_IDS } from "./troop-id.ts";
import { hasTroops, subtractTroops, totalTroops, ZERO_TROOPS, type Troops } from "./troops.ts";

/**
 * The expedition camp (GDD §2.4): a few tents and a flag in another land, one at a time and without levels. Fighters sail there with it, fight
 * from it, come back to it, and sail home when the player calls them. What they win and those they carry wounded go straight to the camp.
 */
export const EXPEDITION_BLOCK_REASONS = ["expedition_out", "no_expedition", "expedition_hq", "too_many_fighters", "at_sea", "marches_out"] as const;
export type ExpeditionBlockReason = (typeof EXPEDITION_BLOCK_REASONS)[number] | "no_troops" | "not_enough_troops" | "insufficient";

export type ExpeditionResult = { readonly ok: true; readonly state: BaseState } | { readonly ok: false; readonly reason: ExpeditionBlockReason; readonly state: BaseState };

/** How many fighters the boats of a camp of this level carry. */
export const expeditionRoom = (hqLevel: number): number => EXPEDITION_ROOM_PER_LEVEL * Math.max(1, Math.floor(hqLevel));

export const expeditionCost = (hqLevel: number): Resources => mapResources((id) => (EXPEDITION_COST_PER_LEVEL[id] ?? 0) * Math.max(1, Math.floor(hqLevel)));

/** Fighters of the expedition camp that are in it now (or at sea with it). */
export const expeditionTroops = (state: Pick<BaseState, "expedition">): Troops => state.expedition?.troops ?? ZERO_TROOPS;

/** Whether the expedition camp stands at `now`: landed, and not yet called home. */
export const expeditionStands = (e: Expedition | undefined, now: number): e is Expedition => e !== undefined && now >= e.arriveAt && e.homeAt === undefined;

/** Why these fighters cannot sail now, or null. The state is already brought up to now. */
export const checkExpedition = (state: BaseState, troops: Troops): ExpeditionBlockReason | null => {
  if (state.expedition !== undefined) return "expedition_out";
  if (state.levels.hq < EXPEDITION_MIN_HQ) return "expedition_hq";
  if (!COMBAT_TROOP_IDS.some((id) => troops[id] > 0)) return "no_troops";
  if (!hasTroops(state.troops, troops)) return "not_enough_troops";
  if (totalTroops(troops) > expeditionRoom(state.levels.hq)) return "too_many_fighters";
  return canAfford(state.resources, expeditionCost(state.levels.hq)) ? null : "insufficient";
};

/** The boats leave at `now` for `at` in `land`. */
export const startExpedition = (state: BaseState, land: BackgroundId, at: MapPoint, troops: Troops, now: number, world: World): ExpeditionResult => {
  const s = advance(state, now, world);
  const reason = checkExpedition(s, troops);
  if (reason !== null) return { ok: false, reason, state: s };
  return {
    ok: true,
    state: { ...s, troops: subtractTroops(s.troops, troops), resources: subtractResources(s.resources, expeditionCost(s.levels.hq)), expedition: { land, at: { x: at.x, y: at.y }, troops, sentAt: now, arriveAt: now + SAIL_MS } },
  };
};

/** Calls the expedition home: everyone must be back in its tents. They sail as long as they came. */
export const recallExpedition = (state: BaseState, now: number, world: World): ExpeditionResult => {
  const s = advance(state, now, world);
  const e = s.expedition;
  if (e === undefined) return { ok: false, reason: "no_expedition", state: s };
  if (!expeditionStands(e, now)) return { ok: false, reason: "at_sea", state: s };
  if (s.marches.some((m) => m.expedition === true)) return { ok: false, reason: "marches_out", state: s };
  return { ok: true, state: { ...s, expedition: { ...e, homeAt: now + SAIL_MS } } };
};
