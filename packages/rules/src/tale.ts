import { advance } from "./advance.ts";
import type { BaseState } from "./base-state.ts";
import type { BackgroundId } from "./background.ts";
import { TALE_IDS, TALE_MIN_HQ, TALES, type TaleId, type TaleOption } from "./data/tales.ts";
import { addShardsToOwned } from "./hero-shards.ts";
import type { World } from "./liberation.ts";
import { storageCapFor } from "./production.ts";
import { canAfford, mapResources, subtractResources, type Resources } from "./resources.ts";
import { hash32, seededRng } from "./rng.ts";
import { stringSeed } from "./tactics.ts";

/** The story of `day` for an account: the twelve in an order of their own, all of them before any comes back. */
export const taleOf = (accountId: string, day: number): TaleId => {
  const n = TALE_IDS.length;
  const round = Math.floor(day / n);
  const order = [...TALE_IDS];
  const rng = seededRng(hash32(stringSeed(accountId), round));
  for (let i = n - 1; i > 0; i--) {
    const j = Math.floor(rng() * (i + 1));
    [order[i], order[j]] = [order[j]!, order[i]!];
  }
  return order[((day % n) + n) % n]!;
};

/** The story waiting in the camp on `day`, or null (too small a camp, or already answered today). */
export const taleWaiting = (s: BaseState, accountId: string, day: number): TaleId | null =>
  s.levels.hq < TALE_MIN_HQ || (s.tale !== undefined && s.tale.day >= day) ? null : taleOf(accountId, day);

export const TALE_BLOCK_REASONS = ["no_tale", "unknown_option", "insufficient"] as const;
export type TaleBlockReason = (typeof TALE_BLOCK_REASONS)[number];

export type TaleResult =
  | { readonly ok: true; readonly state: BaseState }
  | { readonly ok: false; readonly reason: TaleBlockReason; readonly state: BaseState };

const full = (r: Partial<Resources> | undefined): Resources => mapResources((id) => r?.[id] ?? 0);

/** Answers today's story: pays the option's price, then one of its outcomes happens (fixed by the account, the day and the choice). */
export const answerTale = (state: BaseState, option: string, input: { readonly accountId: string; readonly day: number; readonly now: number; readonly world: World; readonly background: BackgroundId }): TaleResult => {
  const s = advance(state, input.now, input.world);
  const id = taleWaiting(s, input.accountId, input.day);
  if (id === null) return { ok: false, reason: "no_tale", state: s };
  const chosen: TaleOption | undefined = TALES[id].options.find((o) => o.id === option);
  if (chosen === undefined) return { ok: false, reason: "unknown_option", state: s };
  const cost = full(chosen.cost);
  if (!canAfford(s.resources, cost)) return { ok: false, reason: "insufficient", state: s };
  let roll = hash32(stringSeed(input.accountId), input.day, stringSeed(option)) % chosen.outcomes.reduce((n, o) => n + o.weight, 0);
  const outcome = chosen.outcomes.find((o) => (roll -= o.weight) < 0) ?? chosen.outcomes[0]!;
  const paid = subtractResources(s.resources, cost);
  const gain = full(outcome.gain);
  const cap = storageCapFor(s);
  const next: BaseState = {
    ...s,
    resources: mapResources((r) => Math.max(paid[r], Math.min(cap[r], paid[r] + gain[r]))),
    troops: { ...s.troops, infantry: s.troops.infantry + (outcome.fighters ?? 0) },
    tale: { day: input.day, id, option, outcome: outcome.id, told: (s.tale?.told ?? 0) + 1 },
  };
  return { ok: true, state: addShardsToOwned(next, input.background, outcome.shards ?? 0) };
};
