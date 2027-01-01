import { advance } from "./advance.ts";
import type { BaseState, MapPoint, MarchState } from "./base-state.ts";
import { lessonBonus } from "./effects.ts";
import type { World } from "./liberation.ts";
import { checkTransport, marchFuelCost, marchPlaceFree, travelMs, type MarchBlockReason } from "./march.ts";
import { targetGone } from "./npc-battle.ts";
import { subtractTroops, type Troops } from "./troops.ts";

/** Nobody knows when a building will be done as its soldiers leave, so their march ends this far off until it is: long after any build. */
export const CREW_STAY_MS = 60 * 24 * 60 * 60_000;

export const CREW_BLOCK = "too_many_marches" satisfies MarchBlockReason;

export type CrewResult = { readonly ok: true; readonly state: BaseState; readonly march: MarchState } | { readonly ok: false; readonly reason: MarchBlockReason; readonly state: BaseState };

/** Soldiers leave to build for the alliance: a march like any other, with a building as its goal. */
export const sendCrew = (state: BaseState, troops: Troops, p: { readonly id: string; readonly building: string; readonly site: MapPoint; readonly from: MapPoint; readonly now: number; readonly world: World }): CrewResult => {
  const s = advance(state, p.now, p.world);
  const reason = marchPlaceFree(s) ? checkTransport(s, troops) : CREW_BLOCK;
  if (reason !== null) return { ok: false, reason, state: s };
  const arriveAt = p.now + travelMs(p.from, p.site, troops, lessonBonus(s, "march_speed"));
  const march: MarchState = {
    id: p.id,
    target: { npcId: `site:${p.building}`, level: 0, x: p.site.x, y: p.site.y },
    from: { x: p.from.x, y: p.from.y },
    troops,
    departAt: p.now,
    arriveAt,
    returnAt: arriveAt + CREW_STAY_MS,
    work: { building: p.building },
    outcome: null,
  };
  return { ok: true, march, state: { ...s, troops: subtractTroops(s.troops, troops), resources: { ...s.resources, fuel: s.resources.fuel - marchFuelCost(troops) }, marches: [...s.marches, march] } };
};

/** The crew `id` sets out for home at `at`: its building is done, or it was called. Nothing changes for one that is gone or already on its way. */
export const crewLeaves = (state: BaseState, id: string, at: number): BaseState => {
  const m = state.marches.find((x) => x.id === id);
  if (m === undefined || m.outcome !== null) return state;
  const leaveSiteAt = Math.max(at, m.arriveAt);
  const back: MarchState = { ...m, leaveSiteAt, returnAt: leaveSiteAt + travelMs(m.target, m.from, m.troops, lessonBonus(state, "march_speed")), outcome: targetGone(m.troops) };
  return { ...state, marches: state.marches.map((x) => (x.id === id ? back : x)) };
};
