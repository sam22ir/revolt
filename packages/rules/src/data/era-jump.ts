import type { Resources } from "../resources.ts";

const DAY_MS = 86_400_000;

/** Water and fuel handed to every base at the jump to the modern era: enough for the first snipers and a tank. */
export const ERA_JUMP_PACK: Resources = { food: 0, materiel: 0, funds: 0, support: 0, water: 300, fuel: 200 };

/** A player who joined in the last this-long of the first era gets the catch-up bundle on top (era plan: late joiners). */
export const CATCH_UP_WINDOW_MS = 4 * DAY_MS;
export const CATCH_UP_PACK: Resources = { food: 600, materiel: 600, funds: 400, support: 0, water: 200, fuel: 150 };

/** Infantry who lived through the first era are veterans: this much more attack, for as many infantry as there are veterans. */
export const VETERAN_ATTACK_BONUS = 0.05;
