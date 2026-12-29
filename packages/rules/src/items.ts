import { advance } from "./advance.ts";
import type { BaseState } from "./base-state.ts";
import { isItemId, ITEM_IDS, ITEMS, MAX_ITEM_HELD, SPEED_WORKS_ON, type ItemId } from "./data/items.ts";
import { runningJob, shortenJob, type JobKind } from "./jobs.ts";
import type { World } from "./liberation.ts";

/** How many of each item: what a bag holds, a reward gives or a use spends. Items not named are none. */
export type ItemCounts = Readonly<Partial<Record<ItemId, number>>>;

export const itemCount = (s: Pick<BaseState, "items">, id: ItemId): number => s.items?.[id] ?? 0;

/** The bag with `give` put in, each item up to MAX_ITEM_HELD. */
export const addItems = (state: BaseState, give: ItemCounts | undefined): BaseState => {
  const named = ITEM_IDS.filter((id) => (give?.[id] ?? 0) > 0);
  if (named.length === 0) return state;
  const items: Partial<Record<ItemId, number>> = { ...state.items };
  for (const id of named) items[id] = Math.min(MAX_ITEM_HELD, itemCount(state, id) + Math.floor(give![id]!));
  return { ...state, items };
};

/** Counts a client sent: a plain object of known items with whole positive numbers, or null. */
export const parseItemCounts = (v: unknown): ItemCounts | null => {
  if (typeof v !== "object" || v === null || Array.isArray(v)) return null;
  const entries = Object.entries(v);
  if (entries.length === 0 || entries.length > ITEM_IDS.length) return null;
  if (!entries.every(([id, n]) => isItemId(id) && typeof n === "number" && Number.isInteger(n) && n > 0 && n <= MAX_ITEM_HELD)) return null;
  return Object.fromEntries(entries) as ItemCounts;
};

export const ITEM_BLOCK_REASONS = ["no_speedup_job", "too_few_items", "wrong_item"] as const;
export type ItemBlockReason = (typeof ITEM_BLOCK_REASONS)[number];

export type UseItemsResult =
  | { readonly ok: true; readonly state: BaseState; readonly appliedMs: number; readonly used: ItemCounts }
  | { readonly ok: false; readonly reason: ItemBlockReason; readonly state: BaseState };

const minuteMs = (id: ItemId): number => ITEMS[id].minutes * 60_000;

/** Long ones first, and of the same length the ones that fit fewer jobs, so what is left over is worth the most. */
const spendingOrder = (ids: readonly ItemId[]): ItemId[] =>
  [...ids].sort((a, b) => ITEMS[b].minutes - ITEMS[a].minutes || SPEED_WORKS_ON[ITEMS[a].kind].length - SPEED_WORKS_ON[ITEMS[b].kind].length);

/**
 * Spends speed-ups on the running job of `job`. What the job no longer needs is not spent: the longest go first, and once it is done the rest
 * stay in the bag. Works on every building's upgrade, the command post's too, with no daily limit: these are earned, not bought.
 */
export const useItems = (state: BaseState, job: JobKind, items: ItemCounts, now: number, world: World): UseItemsResult => {
  const s = advance(state, now, world);
  const ids = ITEM_IDS.filter((id) => (items[id] ?? 0) > 0);
  if (!ids.every((id) => SPEED_WORKS_ON[ITEMS[id].kind].includes(job))) return { ok: false, reason: "wrong_item", state: s };
  if (ids.length === 0 || !ids.every((id) => itemCount(s, id) >= items[id]!)) return { ok: false, reason: "too_few_items", state: s };
  const running = runningJob(s, job, now);
  if (running === null) return { ok: false, reason: "no_speedup_job", state: s };
  let left = running.endsAt - Math.max(now, s.lastUpdated, running.startedAt);
  const used: Partial<Record<ItemId, number>> = {};
  let ms = 0;
  for (const id of spendingOrder(ids)) {
    const n = Math.min(items[id]!, Math.ceil(Math.max(0, left) / minuteMs(id)));
    if (n <= 0) continue;
    used[id] = n;
    ms += n * minuteMs(id);
    left -= n * minuteMs(id);
  }
  const r = shortenJob(s, job, ms, now);
  if (!r.changed) return { ok: false, reason: "no_speedup_job", state: s };
  const bag: Partial<Record<ItemId, number>> = { ...s.items };
  for (const id of ids) {
    const rest = itemCount(s, id) - (used[id] ?? 0);
    if (rest > 0) bag[id] = rest;
    else delete bag[id];
  }
  return { ok: true, state: { ...r.state, items: bag }, appliedMs: running.endsAt - (runningJob(r.state, job, now)?.endsAt ?? Math.max(now, s.lastUpdated)), used };
};

/**
 * The speed-ups that finish `leftMs` of a `job` with the least waste: the longest that still fit, then the shortest one that covers what is
 * left. If the bag cannot finish it, everything useful in it.
 */
export const bestItems = (bag: ItemCounts, job: JobKind, leftMs: number): ItemCounts => {
  const ids = spendingOrder(ITEM_IDS.filter((id) => (bag[id] ?? 0) > 0 && SPEED_WORKS_ON[ITEMS[id].kind].includes(job)));
  const out: Partial<Record<ItemId, number>> = {};
  let left = leftMs;
  for (const id of ids) {
    const n = Math.min(bag[id]!, Math.floor(Math.max(0, left) / minuteMs(id)));
    if (n <= 0) continue;
    out[id] = n;
    left -= n * minuteMs(id);
  }
  if (left > 0) {
    const last = [...ids].reverse().find((id) => (out[id] ?? 0) < bag[id]! && minuteMs(id) >= left) ?? null;
    if (last !== null) out[last] = (out[last] ?? 0) + 1;
    else for (const id of ids) out[id] = bag[id]!;
  }
  return out;
};
