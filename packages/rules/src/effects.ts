import type { BaseState } from "./base-state.ts";
import type { PerkStat } from "./alliance-perks.ts";
import { LESSONS } from "./data/villages.ts";

/**
 * What a player has of `stat`: the lessons they studied (docs/villages-plan.md) and what their alliance gives (alliance-perks.ts).
 * 0 with neither. Fractions add up (two +6% make +12%).
 */
export const lessonBonus = (state: Pick<BaseState, "lessons" | "perks">, stat: PerkStat): number =>
  (state.lessons ?? []).reduce((sum, id) => sum + (LESSONS[id]?.stat === stat ? LESSONS[id].value : 0), state.perks?.[stat] ?? 0);
