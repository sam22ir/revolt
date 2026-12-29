import type { BaseState, MarchOutcome, MarchState } from "./base-state.ts";
import { MAX_TARGET_LEVEL } from "./data/npcs.ts";
import { addShardsToOwned } from "./hero-shards.ts";
import { npcLevel } from "./npc-battle.ts";
import { storageCapFor } from "./production.ts";
import { mapResources } from "./resources.ts";

/** The ladder (GDD §4.5): the target levels a player has beaten, and what the first victory at each pays. */
export const hasBeaten = (s: Pick<BaseState, "beaten">, level: number): boolean => s.beaten?.includes(level) === true;

/** The highest level beaten, 0 for none. */
export const topBeaten = (s: Pick<BaseState, "beaten">): number => Math.max(0, ...(s.beaten ?? []));

/** The rung to try next: one above the highest beaten, or null once the last is. */
export const nextRung = (s: Pick<BaseState, "beaten">): number | null => (topBeaten(s) >= MAX_TARGET_LEVEL ? null : topBeaten(s) + 1);

const isBattle = (m: Pick<MarchState, "siteId" | "aid">): boolean => m.siteId === undefined && m.aid === undefined;

/** Whether the march `id`, which ends in `outcome`, is the player's first victory at its level: no earlier one, and none on its way home before it. */
export const isFirstWin = (s: BaseState, id: string, outcome: MarchOutcome): boolean => {
  const m = s.marches.find((x) => x.id === id);
  if (m === undefined || outcome.result !== "victory" || !isBattle(m)) return false;
  if ((npcLevel(m.target.level)?.firstWin ?? null) === null || hasBeaten(s, m.target.level)) return false;
  return !s.marches.some((x) => x.id !== id && isBattle(x) && x.target.level === m.target.level && x.outcome?.result === "victory" && (x.returnAt < m.returnAt || (x.returnAt === m.returnAt && x.id < id)));
};

/** A victorious march is home: its level is marked beaten and, the first time, pays its reward (stores fill up to the cap, like loot). */
export const climb = (s: BaseState, march: MarchState | undefined, outcome: MarchOutcome): BaseState => {
  if (march === undefined || outcome.result !== "victory" || !isBattle(march)) return s;
  const level = march.target.level;
  const first = npcLevel(level)?.firstWin ?? null;
  if (first === null || hasBeaten(s, level)) return s;
  const cap = storageCapFor(s);
  const resources = mapResources((id) => Math.max(s.resources[id], Math.min(cap[id], s.resources[id] + first.resources[id])));
  return addShardsToOwned({ ...s, resources, beaten: [...(s.beaten ?? []), level].sort((a, b) => a - b) }, null, first.shards);
};
