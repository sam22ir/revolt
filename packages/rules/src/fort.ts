import type { BattleReport } from "./wire.ts";
import { FORT_DAMAGE_PER_LEVEL, FORT_PART_IDS, FORT_PARTS, FORT_STRONG_TACTIC_BONUS, type FortPartId } from "./data/fort.ts";
import { npcWorth } from "./npc-battle.ts";
import { tacticMatch } from "./tactics.ts";

/** The ledger key an alliance's damage is summed under: `fort:<week>:<alliance>`. */
export const fortKey = (week: number, allianceId: string): string => `fort:${week}:${allianceId}`;

export const fortClaimKey = (week: number, part: FortPartId): string => `fort:${week}:${part}`;

/** Whether the march fought the way its target was weakest. */
export const usedStrongTactic = (r: Pick<BattleReport, "tactic" | "posture">): boolean =>
  r.tactic !== undefined && r.posture !== undefined && tacticMatch(r.tactic, r.posture) === "strong";

/** What one battle does to the alliance's fort: victories over colonial targets only. */
export const fortDamage = (r: Pick<BattleReport, "result" | "target" | "tactic" | "posture">): number =>
  r.result !== "victory" || r.target.kind === null ? 0 : Math.round(FORT_DAMAGE_PER_LEVEL * npcWorth(r.target.level) * (usedStrongTactic(r) ? FORT_STRONG_TACTIC_BONUS : 1));

export const fallenParts = (damage: number): readonly FortPartId[] => FORT_PART_IDS.filter((id) => damage >= FORT_PARTS[id].at);

export const FORT_BLOCK_REASONS = ["not_member", "not_fallen", "no_part_in_it", "already_claimed"] as const;
export type FortBlockReason = (typeof FORT_BLOCK_REASONS)[number];

/** Why a member cannot be paid for `part` yet, or null. */
export const checkFortClaim = (damage: number, mine: number, claimed: ReadonlySet<FortPartId>, part: FortPartId): FortBlockReason | null => {
  if (claimed.has(part)) return "already_claimed";
  if (damage < FORT_PARTS[part].at) return "not_fallen";
  return mine > 0 ? null : "no_part_in_it";
};
