import { abroadLoss } from "./lands.ts";
import type { BaseState } from "./base-state.ts";
import type { PerkStat } from "./alliance-perks.ts";
import { LESSONS } from "./data/villages.ts";

/**
 * What a player has of `stat`: the lessons they studied (docs/villages-plan.md) and what their alliance gives (alliance-perks.ts).
 * less what living abroad takes (lands.ts). 0 with none of them. Fractions add up (two +6% make +12%).
 */
export const lessonBonus = (state: Pick<BaseState, "lessons" | "perks" | "abroad">, stat: PerkStat): number =>
  (state.lessons ?? []).reduce((sum, id) => sum + (LESSONS[id]?.stat === stat ? LESSONS[id].value : 0), (state.perks?.[stat] ?? 0) - abroadLoss(state, stat));
