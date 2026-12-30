import { hash32 } from "./rng.ts";

/** Stable 32-bit seed of a string (an id). */
export const stringSeed = (s: string): number => hash32(...Array.from(s, (ch) => ch.charCodeAt(0)));
