import { NO_BATTLE_MODIFIER, type BattleModifier } from "./battle.ts";
import type { NpcKind } from "./data/npcs.ts";
import { mapTroops } from "./troops.ts";
import { KIND_AGAINST, NIGHT_WAIT_MS, POSTURE_WEIGHTS, POSTURES, TACTIC_EFFECT, TACTIC_MATCH, type Posture, type Tactic, type TacticMatch } from "./data/tactics.ts";
import { hash32 } from "./rng.ts";

/** Stable 32-bit seed of a string (an id). */
export const stringSeed = (s: string): number => hash32(...Array.from(s, (ch) => ch.charCodeAt(0)));

/** How the target `npcId` stands. A pure function of its id, so the server, the forecast and the client agree without sending it. */
export const postureOf = (npcId: string, kind: NpcKind): Posture => {
  let roll = hash32(stringSeed(npcId), 71) % 100;
  const weights = POSTURE_WEIGHTS[kind];
  for (let i = 0; i < POSTURES.length; i++) {
    roll -= weights[i]!;
    if (roll < 0) return POSTURES[i]!;
  }
  return "camped";
};

export const tacticMatch = (tactic: Tactic, posture: Posture): TacticMatch => TACTIC_MATCH[tactic][posture];

/** What choosing `tactic` against `posture` does to the march. Without a tactic (a rally, an older march) nothing changes. */
export const tacticModifier = (tactic: Tactic | undefined, posture: Posture): BattleModifier => {
  if (tactic === undefined) return NO_BATTLE_MODIFIER;
  const { attack: a, damageTaken } = TACTIC_EFFECT[tacticMatch(tactic, posture)];
  return { attack: mapTroops(() => a), damageTaken };
};

/** What the kinds of fighters in a march are worth against `posture`: damage only. */
export const kindModifier = (posture: Posture): BattleModifier => ({
  attack: mapTroops((id) => (id in KIND_AGAINST ? KIND_AGAINST[id as keyof typeof KIND_AGAINST][posture] : 1)),
  damageTaken: 1,
});

export const tacticWaitMs = (tactic: Tactic | undefined): number => (tactic === "night" ? NIGHT_WAIT_MS : 0);
