/** What the player can order when an army sweep is announced. */
export const SWEEP_CHOICES = ["defend", "hide", "move"] as const;
export type SweepChoice = (typeof SWEEP_CHOICES)[number];

export const isSweepChoice = (v: unknown): v is SweepChoice => SWEEP_CHOICES.some((c) => c === v);

/** Army sweep bookkeeping on a base. */
export interface SweepLedger {
  /** The last sweep window settled. */
  readonly settledWindow: number;
  /** No sweep arrives before this (epoch ms). */
  readonly calmUntil: number;
  /** The order given for the sweep of `window`, or null. A camp that gave none hides. */
  readonly order: { readonly window: number; readonly choice: SweepChoice } | null;
  /** Sweeps the camp has come through, however it did. */
  readonly survived: number;
  /** Of those, the ones beaten off in a fight. */
  readonly beaten: number;
}
