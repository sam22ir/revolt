import { advance } from "./advance.ts";
import { aidOutcome } from "./aid.ts";
import type { BaseState, Expedition, MarchOutcome, MarchState } from "./base-state.ts";
import { MARCH_ITEM, MARCH_ITEM_SHARE } from "./data/items.ts";
import { itemCount } from "./items.ts";
import type { World } from "./liberation.ts";
import { targetGone } from "./npc-battle.ts";

/**
 * Orders for a march that is already out (GDD §4.5): hurry, and turn back. Both only move its times, so where it is never jumps: the way
 * behind it shrinks by the same share as the way ahead. A rally walks at everyone's pace, a strike on the capital has no road, and a
 * friend counts on the fighters lent to them, so those take no orders on their way out.
 */
export const MARCH_ORDER_BLOCK_REASONS = ["no_such_march", "march_fixed", "not_moving", "too_few_items", "already_leaving"] as const;
export type MarchOrderBlockReason = (typeof MARCH_ORDER_BLOCK_REASONS)[number];

export type MarchOrderResult<T> = ({ readonly ok: true; readonly state: BaseState } & T) | { readonly ok: false; readonly reason: MarchOrderBlockReason; readonly state: BaseState };

/** The id a player uses for the group in the tents. */
export const TENTS = "tents";

/** When a march sets out for home: the moment it arrived, unless it stays at its goal. */
export const leavesAt = (m: Pick<MarchState, "departAt" | "arriveAt" | "returnAt" | "leaveSiteAt" | "siteId" | "guard" | "work" | "aid">): number =>
  m.leaveSiteAt ?? (m.siteId !== undefined || m.guard !== undefined || m.work !== undefined || m.aid !== undefined ? Math.max(m.arriveAt, m.returnAt - (m.arriveAt - m.departAt)) : m.arriveAt);

export type MarchLeg = "out" | "there" | "home";

export const legOf = (m: MarchState, now: number): MarchLeg => (now < m.arriveAt ? "out" : now < leavesAt(m) ? "there" : "home");

/** Whether it goes its own way, so an order can reach it on `leg`. On the way home every march does. */
const free = (m: MarchState, leg: MarchLeg): boolean => leg === "home" || (m.rallyId === undefined && m.capital === undefined && m.guard === undefined);

/** `at` as it must have been for the same place on the way, when what is left of it takes `1 - share` of its time. */
const nearer = (at: number, now: number, share: number): number => Math.round(now + (at - now) * (1 - share));

/** The march after it was told to hurry: `share` off the way ahead. Null when it is not walking, or takes no orders. */
export const hastened = (m: MarchState, now: number, share = MARCH_ITEM_SHARE): MarchState | null => {
  const leg = legOf(m, now);
  if (leg === "there" || !free(m, leg)) return null;
  if (leg === "home") return { ...m, leaveSiteAt: nearer(leavesAt(m), now, share), returnAt: nearer(m.returnAt, now, share) };
  const arriveAt = nearer(m.arriveAt, now, share);
  const saved = m.arriveAt - arriveAt;
  // Those who stay at their goal stay as long as before, and everyone walks home at their own pace.
  const stays = m.siteId !== undefined || m.work !== undefined || m.aid !== undefined || m.leaveSiteAt !== undefined;
  return { ...m, departAt: nearer(m.departAt, now, share), arriveAt, returnAt: m.returnAt - saved, ...(stays ? { leaveSiteAt: leavesAt(m) - saved } : {}) };
};

/** The expedition on its way, hurried likewise; null when its tents stand. */
export const hastenedTents = (e: Expedition, now: number, share = MARCH_ITEM_SHARE): Expedition | null => {
  if (e.homeAt !== undefined) return { ...e, sentAt: nearer(e.sentAt, now, share), homeAt: nearer(e.homeAt, now, share) };
  return now < e.arriveAt ? { ...e, sentAt: nearer(e.sentAt, now, share), arriveAt: nearer(e.arriveAt, now, share) } : null;
};

/** A march on its way out turns round where it is: it is home after as long as it walked. */
export const turnedRound = (m: MarchState, now: number, outcome: MarchOutcome = m.aid === undefined ? targetGone(m.troops) : aidOutcome(m.troops, m.aid.cost, false)): MarchState => {
  const turn = now - (m.arriveAt - now);
  return { ...m, arriveAt: turn, leaveSiteAt: turn, returnAt: now + (now - m.departAt), turned: true, outcome };
};

/** Spends the item on the march `id` (or on TENTS). The state is brought up to `now` first. */
export const hastenMarch = (state: BaseState, id: string, now: number, world: World): MarchOrderResult<{ readonly march: MarchState | null }> => {
  const s = advance(state, now, world);
  const no = (reason: MarchOrderBlockReason): MarchOrderResult<never> => ({ ok: false, reason, state: s });
  const march = s.marches.find((m) => m.id === id);
  if (id === TENTS ? s.expedition === undefined : march === undefined) return no("no_such_march");
  if (march !== undefined && !free(march, legOf(march, now))) return no("march_fixed");
  const faster = march === undefined ? null : hastened(march, now);
  const tents = id === TENTS && s.expedition !== undefined ? hastenedTents(s.expedition, now) : null;
  if (faster === null && tents === null) return no("not_moving");
  if (itemCount(s, MARCH_ITEM) < 1) return no("too_few_items");
  const { [MARCH_ITEM]: have = 0, ...bag } = s.items ?? {};
  const items = have > 1 ? { ...bag, [MARCH_ITEM]: have - 1 } : bag;
  return { ok: true, march: faster, state: { ...s, items, ...(tents === null ? {} : { expedition: tents }), marches: faster === null ? s.marches : s.marches.map((m) => (m.id === id ? faster : m)) } };
};

/** Calls a march back that has not reached its goal. One that has (a harvest, soldiers building) is called home by whoever keeps the goal. */
export const turnMarch = (state: BaseState, id: string, now: number, world: World): MarchOrderResult<{ readonly march: MarchState }> => {
  const s = advance(state, now, world);
  const no = (reason: MarchOrderBlockReason): MarchOrderResult<never> => ({ ok: false, reason, state: s });
  const march = s.marches.find((m) => m.id === id);
  if (march === undefined) return no("no_such_march");
  if (!free(march, "out")) return no("march_fixed");
  if (march.outcome !== null || legOf(march, now) !== "out") return no("already_leaving");
  const back = turnedRound(march, now);
  return { ok: true, march: back, state: { ...s, marches: s.marches.map((m) => (m.id === id ? back : m)) } };
};
