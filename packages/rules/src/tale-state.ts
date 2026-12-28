import type { TaleId } from "./data/tales.ts";

/** The camp story a player last answered: which day's, what they chose, and how it turned out. */
export interface TaleAnswer {
  readonly day: number;
  readonly id: TaleId;
  readonly option: string;
  readonly outcome: string;
  /** Stories answered in all. */
  readonly told: number;
}
