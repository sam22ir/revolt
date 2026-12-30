import type { FIGHTER_IDS } from "../troop-id.ts";
import type { NpcKind } from "./npcs.ts";

/** How a march fights (GDD §4.6): in the open, from hiding, or after dark. */
export const TACTICS = ["assault", "ambush", "night"] as const;
export type Tactic = (typeof TACTICS)[number];

export const isTactic = (v: unknown): v is Tactic => TACTICS.some((t) => t === v);

/** How a colonial target stands when it is found: on the road, resting, or behind its walls. */
export const POSTURES = ["moving", "camped", "dug_in"] as const;
export type Posture = (typeof POSTURES)[number];

/** Chances (percent) of each posture, in POSTURES order, by what the target is. */
export const POSTURE_WEIGHTS: Readonly<Record<NpcKind, readonly [number, number, number]>> = {
  patrol: [60, 30, 10],
  convoy: [70, 30, 0],
  outpost: [0, 55, 45],
  garrison: [0, 40, 60],
  fortified_line: [0, 30, 70],
};

export type TacticMatch = "strong" | "even" | "weak";

/** Each tactic beats one posture, is held off by another, and is even against the third. */
export const TACTIC_MATCH: Readonly<Record<Tactic, Readonly<Record<Posture, TacticMatch>>>> = {
  ambush: { moving: "strong", camped: "even", dug_in: "weak" },
  night: { moving: "weak", camped: "strong", dug_in: "even" },
  assault: { moving: "even", camped: "weak", dug_in: "strong" },
};

/** What a match does to the attackers: their damage, and the damage they take. */
export const TACTIC_EFFECT: Readonly<Record<TacticMatch, { readonly attack: number; readonly damageTaken: number }>> = {
  strong: { attack: 1.3, damageTaken: 0.75 },
  even: { attack: 1, damageTaken: 1 },
  weak: { attack: 0.85, damageTaken: 1.15 },
};

/**
 * What each kind of fighter does to an enemy by how it stands: scouts catch what moves, mountain fighters take camps by surprise,
 * saboteurs open walls. The damage they deal is multiplied by this. Mountain fighters are never worse than plain, so a young camp is not wrong to
 * send them anywhere.
 */
export const KIND_AGAINST: Readonly<Record<(typeof FIGHTER_IDS)[number], Readonly<Record<Posture, number>>>> = {
  infantry: { moving: 1, camped: 1.35, dug_in: 1 },
  scout: { moving: 1.6, camped: 1, dug_in: 0.7 },
  saboteur: { moving: 0.7, camped: 1, dug_in: 1.6 },
};

/** A night attack waits for the dark before it moves. */
export const NIGHT_WAIT_MS = 60_000;
